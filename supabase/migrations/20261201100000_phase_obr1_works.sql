-- OBR-1: expediente inicial de obra adjudicada.
-- No sincroniza importes ni modifica presupuestos o licitaciones.

alter table public.organization_member_capabilities
  drop constraint if exists organization_member_capabilities_capability_check;
alter table public.organization_member_capabilities
  add constraint organization_member_capabilities_capability_check
  check (capability in (
    'labor_records_manage', 'labor_documents_manage',
    'payroll_documents_read', 'payroll_documents_manage',
    'tenders_manage', 'works_manage'
  ));

do $$ begin
  if not exists (select 1 from pg_constraint where conname='tenders_id_organization_unique') then
    alter table public.tenders add constraint tenders_id_organization_unique unique (id, organization_id);
  end if;
end $$;

create table if not exists public.works (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  tender_id uuid not null references public.tenders(id) on delete restrict,
  budget_id uuid references public.budgets(id) on delete set null,
  internal_identifier text not null,
  work_code text,
  name text not null,
  execution_location text,
  locality text,
  province text,
  responsible_user_id uuid references auth.users(id),
  planned_start_date date,
  planned_end_date date,
  actual_start_date date,
  actual_end_date date,
  status text not null default 'draft' check (status in ('draft','planning','active','suspended','completed','archived')),
  observations text,
  revision integer not null default 1 check (revision > 0),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, internal_identifier),
  unique (organization_id, tender_id),
  constraint works_dates_coherent check (
    (planned_end_date is null or planned_start_date is null or planned_end_date >= planned_start_date)
    and (actual_end_date is null or actual_start_date is null or actual_end_date >= actual_start_date)
  ),
  constraint works_org_tender_fk foreign key (tender_id, organization_id)
    references public.tenders(id, organization_id) on delete restrict
);

create index if not exists works_organization_status_idx on public.works(organization_id, status);
create index if not exists works_dates_idx on public.works(planned_start_date, planned_end_date);

create table if not exists public.work_audit_log (
  id bigint generated always as identity primary key,
  work_id uuid not null references public.works(id) on delete restrict,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  actor_id uuid not null references auth.users(id),
  action text not null check (action in ('created','updated','status_changed','archived')),
  previous_values jsonb not null default '{}'::jsonb,
  next_values jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now()
);

alter table public.works enable row level security;
alter table public.work_audit_log enable row level security;
revoke all on public.works, public.work_audit_log from public, anon, authenticated;
grant select on public.works, public.work_audit_log to authenticated;

create or replace function public.work_can_manage(target_organization_id uuid)
returns boolean language sql stable security definer set search_path = public, auth, pg_temp as $$
  select auth.uid() is not null and (
    public.is_organization_owner(target_organization_id)
    or public.has_worker_capability(target_organization_id, 'works_manage')
  );
$$;
alter function public.work_can_manage(uuid) owner to postgres;
revoke all on function public.work_can_manage(uuid) from public, anon;
grant execute on function public.work_can_manage(uuid) to authenticated;

drop policy if exists works_select_authorized on public.works;
create policy works_select_authorized on public.works for select using (
  public.work_can_manage(organization_id)
);
drop policy if exists work_audit_select_authorized on public.work_audit_log;
create policy work_audit_select_authorized on public.work_audit_log for select using (
  public.work_can_manage(organization_id)
);

create or replace function public.create_work(payload jsonb)
returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare
  v_org uuid := nullif(payload->>'organization_id','')::uuid;
  v_tender public.tenders;
  v_work public.works;
begin
  if not public.work_can_manage(v_org) then raise exception using errcode='42501', message='No autorizado'; end if;
  select * into v_tender from public.tenders where id=nullif(payload->>'tender_id','')::uuid and organization_id=v_org for share;
  if not found or v_tender.status <> 'awarded' then
    raise exception using errcode='22023', message='La obra debe partir de una licitación adjudicada';
  end if;
  if nullif(payload->>'name','') is null then raise exception using errcode='22023', message='El nombre de obra es obligatorio'; end if;
  insert into public.works (
    organization_id,tender_id,budget_id,internal_identifier,work_code,name,
    execution_location,locality,province,responsible_user_id,planned_start_date,
    planned_end_date,observations,created_by
  ) values (
    v_org,(payload->>'tender_id')::uuid,nullif(payload->>'budget_id','')::uuid,
    coalesce(nullif(payload->>'internal_identifier',''),'OBR-'||substr(gen_random_uuid()::text,1,8)),
    nullif(payload->>'work_code',''),payload->>'name',nullif(payload->>'execution_location',''),
    nullif(payload->>'locality',''),nullif(payload->>'province',''),
    nullif(payload->>'responsible_user_id','')::uuid,nullif(payload->>'planned_start_date','')::date,
    nullif(payload->>'planned_end_date','')::date,nullif(payload->>'observations',''),auth.uid()
  ) returning * into v_work;
  if v_work.budget_id is not null and not exists (
    select 1 from public.budgets b where b.id=v_work.budget_id and b.organization_id=v_org
  ) then raise exception using errcode='42501', message='El presupuesto no pertenece a la organización'; end if;
  insert into public.work_audit_log(work_id,organization_id,actor_id,action,next_values)
    values(v_work.id,v_org,auth.uid(),'created',to_jsonb(v_work));
  return to_jsonb(v_work);
exception when unique_violation then
  raise exception using errcode='23505', message='Ya existe una obra para esta licitación o identificador';
end;
$$;

create or replace function public.update_work(work_id uuid, payload jsonb, expected_revision integer)
returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare old public.works; v public.works;
begin
  select * into old from public.works where id=work_id for update;
  if not found or not public.work_can_manage(old.organization_id) then raise exception using errcode='42501', message='No autorizado'; end if;
  if old.revision <> expected_revision then raise sqlstate 'PT409' using message='La obra ha cambiado. Actualiza los datos'; end if;
  update public.works set
    internal_identifier=case when payload ? 'internal_identifier' then coalesce(nullif(payload->>'internal_identifier',''),internal_identifier) else internal_identifier end,
    work_code=case when payload ? 'work_code' then nullif(payload->>'work_code','') else work_code end,
    name=case when payload ? 'name' then coalesce(nullif(payload->>'name',''),name) else name end,
    execution_location=case when payload ? 'execution_location' then nullif(payload->>'execution_location','') else execution_location end,
    locality=case when payload ? 'locality' then nullif(payload->>'locality','') else locality end,
    province=case when payload ? 'province' then nullif(payload->>'province','') else province end,
    responsible_user_id=case when payload ? 'responsible_user_id' then nullif(payload->>'responsible_user_id','')::uuid else responsible_user_id end,
    planned_start_date=case when payload ? 'planned_start_date' then nullif(payload->>'planned_start_date','')::date else planned_start_date end,
    planned_end_date=case when payload ? 'planned_end_date' then nullif(payload->>'planned_end_date','')::date else planned_end_date end,
    actual_start_date=case when payload ? 'actual_start_date' then nullif(payload->>'actual_start_date','')::date else actual_start_date end,
    actual_end_date=case when payload ? 'actual_end_date' then nullif(payload->>'actual_end_date','')::date else actual_end_date end,
    observations=case when payload ? 'observations' then nullif(payload->>'observations','') else observations end,
    revision=revision+1,updated_at=now()
  where id=work_id returning * into v;
  insert into public.work_audit_log(work_id,organization_id,actor_id,action,previous_values,next_values)
    values(work_id,v.organization_id,auth.uid(),'updated',to_jsonb(old),to_jsonb(v));
  return to_jsonb(v);
end;
$$;

create or replace function public.change_work_status(work_id uuid, next_status text, expected_revision integer)
returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare old public.works; v public.works;
begin
  select * into old from public.works where id=work_id for update;
  if not found or not public.work_can_manage(old.organization_id) then raise exception using errcode='42501', message='No autorizado'; end if;
  if old.revision <> expected_revision then raise sqlstate 'PT409' using message='La obra ha cambiado. Actualiza los datos'; end if;
  if not ((old.status='draft' and next_status='planning') or (old.status='planning' and next_status in ('active','archived')) or (old.status='active' and next_status in ('suspended','completed')) or (old.status='suspended' and next_status in ('active','archived')) or (old.status='completed' and next_status='archived')) then
    raise exception using errcode='22023', message='Transición de estado no permitida';
  end if;
  update public.works set status=next_status,revision=revision+1,updated_at=now() where id=work_id returning * into v;
  insert into public.work_audit_log(work_id,organization_id,actor_id,action,previous_values,next_values)
    values(work_id,v.organization_id,auth.uid(),case when next_status='archived' then 'archived' else 'status_changed' end,jsonb_build_object('status',old.status,'revision',old.revision),jsonb_build_object('status',v.status,'revision',v.revision));
  return to_jsonb(v);
end;
$$;

alter function public.create_work(jsonb) owner to postgres;
alter function public.update_work(uuid,jsonb,integer) owner to postgres;
alter function public.change_work_status(uuid,text,integer) owner to postgres;
revoke all on function public.create_work(jsonb),public.update_work(uuid,jsonb,integer),public.change_work_status(uuid,text,integer) from public,anon;
grant execute on function public.create_work(jsonb),public.update_work(uuid,jsonb,integer),public.change_work_status(uuid,text,integer) to authenticated;
