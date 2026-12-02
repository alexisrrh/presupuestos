-- LIC-1: expedientes de licitación. No crea obras ni modifica presupuestos.

alter table public.organization_member_capabilities
  drop constraint if exists organization_member_capabilities_capability_check;
alter table public.organization_member_capabilities
  add constraint organization_member_capabilities_capability_check
  check (capability in (
    'labor_records_manage', 'labor_documents_manage',
    'payroll_documents_read', 'payroll_documents_manage', 'tenders_manage'
  ));

create table if not exists public.tenders (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  internal_identifier text not null,
  external_reference text,
  contracting_body text,
  title text not null,
  description text,
  locality text,
  province text,
  execution_location text,
  official_url text,
  status text not null default 'study' check (status in ('study','offer_preparation','submitted','awarded','not_awarded','withdrawn','archived')),
  responsible_user_id uuid references auth.users(id),
  base_amount numeric(14,2),
  vat_rate numeric(5,2),
  total_amount numeric(14,2),
  own_offer_amount numeric(14,2),
  submission_deadline timestamptz,
  timezone text,
  execution_term numeric(10,2),
  execution_term_unit text check (execution_term_unit is null or execution_term_unit in ('days','weeks','months')),
  budget_id uuid references public.budgets(id) on delete set null,
  observations text,
  revision integer not null default 1 check (revision > 0),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  external_reference_normalized text generated always as (nullif(lower(btrim(external_reference)), '')) stored,
  unique (organization_id, internal_identifier)
);

create unique index if not exists tenders_external_reference_unique
  on public.tenders (organization_id, lower(btrim(contracting_body)), external_reference_normalized)
  where external_reference_normalized is not null;
create index if not exists tenders_organization_status_idx on public.tenders(organization_id, status);
create index if not exists tenders_deadline_idx on public.tenders(submission_deadline);

create table if not exists public.tender_audit_log (
  id bigint generated always as identity primary key,
  tender_id uuid not null references public.tenders(id) on delete restrict,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  actor_id uuid not null references auth.users(id),
  action text not null check (action in ('created','updated','status_changed','responsible_changed','budget_linked','archived')),
  previous_values jsonb not null default '{}'::jsonb,
  next_values jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now()
);

alter table public.tenders enable row level security;
alter table public.tender_audit_log enable row level security;
revoke all on public.tenders, public.tender_audit_log from public, anon, authenticated;
grant select on public.tenders, public.tender_audit_log to authenticated;

drop policy if exists tenders_select_authorized on public.tenders;
create policy tenders_select_authorized on public.tenders for select using (
  public.is_organization_admin(organization_id)
  or public.has_worker_capability(organization_id, 'tenders_manage')
);
drop policy if exists tender_audit_select_authorized on public.tender_audit_log;
create policy tender_audit_select_authorized on public.tender_audit_log for select using (
  public.is_organization_admin(organization_id)
  or public.has_worker_capability(organization_id, 'tenders_manage')
);

create or replace function public.tender_can_manage(target_organization_id uuid)
returns boolean language sql stable security definer set search_path = public, auth as $$
  select auth.uid() is not null and (
    public.is_organization_admin(target_organization_id)
    or public.has_worker_capability(target_organization_id, 'tenders_manage')
  );
$$;
alter function public.tender_can_manage(uuid) owner to postgres;
revoke all on function public.tender_can_manage(uuid) from public, anon;
grant execute on function public.tender_can_manage(uuid) to authenticated;

create or replace function public.create_tender(payload jsonb)
returns jsonb language plpgsql security definer set search_path = public, auth as $$
declare
  v_org uuid := nullif(payload->>'organization_id','')::uuid;
  v_id uuid;
  v_row public.tenders;
begin
  if not public.tender_can_manage(v_org) then raise exception using errcode='42501', message='No autorizado'; end if;
  if nullif(payload->>'title','') is null then raise exception using errcode='22023', message='El título es obligatorio'; end if;
  insert into public.tenders (
    organization_id, internal_identifier, external_reference, contracting_body, title,
    description, locality, province, execution_location, official_url, responsible_user_id,
    base_amount, vat_rate, total_amount, own_offer_amount, submission_deadline, timezone,
    execution_term, execution_term_unit, budget_id, observations, created_by
  ) values (
    v_org, coalesce(nullif(payload->>'internal_identifier',''), 'LIC-' || substr(gen_random_uuid()::text,1,8)),
    nullif(payload->>'external_reference',''), nullif(payload->>'contracting_body',''), payload->>'title',
    nullif(payload->>'description',''), nullif(payload->>'locality',''), nullif(payload->>'province',''),
    nullif(payload->>'execution_location',''), nullif(payload->>'official_url',''), nullif(payload->>'responsible_user_id','')::uuid,
    nullif(payload->>'base_amount','')::numeric, nullif(payload->>'vat_rate','')::numeric,
    nullif(payload->>'total_amount','')::numeric, nullif(payload->>'own_offer_amount','')::numeric,
    nullif(payload->>'submission_deadline','')::timestamptz, nullif(payload->>'timezone',''),
    nullif(payload->>'execution_term','')::numeric, nullif(payload->>'execution_term_unit',''),
    nullif(payload->>'budget_id','')::uuid, nullif(payload->>'observations',''), auth.uid()
  ) returning * into v_row;
  if v_row.budget_id is not null and not exists (select 1 from public.budgets b where b.id=v_row.budget_id and b.organization_id=v_org) then
    raise exception using errcode='42501', message='El presupuesto no pertenece a la organización';
  end if;
  insert into public.tender_audit_log(tender_id, organization_id, actor_id, action, next_values)
    values (v_row.id, v_org, auth.uid(), 'created', to_jsonb(v_row));
  return to_jsonb(v_row);
exception when unique_violation then
  raise exception using errcode='23505', message='Ya existe un expediente con esa referencia';
end;
$$;

create or replace function public.update_tender(tender_id uuid, payload jsonb, expected_revision integer)
returns jsonb language plpgsql security definer set search_path = public, auth as $$
declare old public.tenders; v public.tenders;
begin
  select * into old from public.tenders where id=tender_id for update;
  if not found or not public.tender_can_manage(old.organization_id) then raise exception using errcode='42501', message='No autorizado'; end if;
  if old.revision <> expected_revision then raise sqlstate 'PT409' using message='El expediente ha cambiado. Actualiza los datos'; end if;
  update public.tenders set
    external_reference = case when payload ? 'external_reference' then nullif(payload->>'external_reference','') else external_reference end,
    contracting_body = case when payload ? 'contracting_body' then nullif(payload->>'contracting_body','') else contracting_body end,
    title = case when payload ? 'title' then coalesce(nullif(payload->>'title',''), title) else title end,
    description = case when payload ? 'description' then nullif(payload->>'description','') else description end,
    locality = case when payload ? 'locality' then nullif(payload->>'locality','') else locality end,
    province = case when payload ? 'province' then nullif(payload->>'province','') else province end,
    execution_location = case when payload ? 'execution_location' then nullif(payload->>'execution_location','') else execution_location end,
    official_url = case when payload ? 'official_url' then nullif(payload->>'official_url','') else official_url end,
    responsible_user_id = case when payload ? 'responsible_user_id' then nullif(payload->>'responsible_user_id','')::uuid else responsible_user_id end,
    base_amount = case when payload ? 'base_amount' then nullif(payload->>'base_amount','')::numeric else base_amount end,
    vat_rate = case when payload ? 'vat_rate' then nullif(payload->>'vat_rate','')::numeric else vat_rate end,
    total_amount = case when payload ? 'total_amount' then nullif(payload->>'total_amount','')::numeric else total_amount end,
    own_offer_amount = case when payload ? 'own_offer_amount' then nullif(payload->>'own_offer_amount','')::numeric else own_offer_amount end,
    submission_deadline = case when payload ? 'submission_deadline' then nullif(payload->>'submission_deadline','')::timestamptz else submission_deadline end,
    timezone = case when payload ? 'timezone' then nullif(payload->>'timezone','') else timezone end,
    execution_term = case when payload ? 'execution_term' then nullif(payload->>'execution_term','')::numeric else execution_term end,
    execution_term_unit = case when payload ? 'execution_term_unit' then nullif(payload->>'execution_term_unit','') else execution_term_unit end,
    budget_id = case when payload ? 'budget_id' then nullif(payload->>'budget_id','')::uuid else budget_id end,
    observations = case when payload ? 'observations' then nullif(payload->>'observations','') else observations end,
    revision = revision + 1, updated_at = now()
  where id=tender_id returning * into v;
  if v.budget_id is not null and not exists (select 1 from public.budgets b where b.id=v.budget_id and b.organization_id=v.organization_id) then raise exception using errcode='42501', message='El presupuesto no pertenece a la organización'; end if;
  insert into public.tender_audit_log(tender_id, organization_id, actor_id, action, previous_values, next_values)
    values(tender_id,v.organization_id,auth.uid(),'updated',to_jsonb(old),to_jsonb(v));
  return to_jsonb(v);
end;
$$;

create or replace function public.change_tender_status(tender_id uuid, next_status text, expected_revision integer)
returns jsonb language plpgsql security definer set search_path = public, auth as $$
declare old public.tenders; v public.tenders;
begin
  select * into old from public.tenders where id=tender_id for update;
  if not found or not public.tender_can_manage(old.organization_id) then raise exception using errcode='42501', message='No autorizado'; end if;
  if old.revision <> expected_revision then raise sqlstate 'PT409' using message='El expediente ha cambiado. Actualiza los datos'; end if;
  if not ((old.status='study' and next_status='offer_preparation') or (old.status='offer_preparation' and next_status='submitted') or (old.status='submitted' and next_status in ('awarded','not_awarded','withdrawn')) or (old.status in ('awarded','not_awarded','withdrawn') and next_status='archived')) then
    raise exception using errcode='22023', message='Transición de estado no permitida';
  end if;
  update public.tenders set status=next_status, revision=revision+1, updated_at=now() where id=tender_id returning * into v;
  insert into public.tender_audit_log(tender_id, organization_id, actor_id, action, previous_values, next_values)
    values(tender_id,v.organization_id,auth.uid(),case when next_status='archived' then 'archived' else 'status_changed' end,jsonb_build_object('status',old.status,'revision',old.revision),jsonb_build_object('status',v.status,'revision',v.revision));
  return to_jsonb(v);
end;
$$;

alter function public.create_tender(jsonb) owner to postgres;
alter function public.update_tender(uuid,jsonb,integer) owner to postgres;
alter function public.change_tender_status(uuid,text,integer) owner to postgres;
revoke all on function public.create_tender(jsonb), public.update_tender(uuid,jsonb,integer), public.change_tender_status(uuid,text,integer) from public, anon;
grant execute on function public.create_tender(jsonb), public.update_tender(uuid,jsonb,integer), public.change_tender_status(uuid,text,integer) to authenticated;
