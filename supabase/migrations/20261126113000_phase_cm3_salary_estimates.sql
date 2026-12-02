-- CM-3: referencias salariales versionadas y previsión orientativa.
-- No representa nóminas oficiales ni calcula retenciones, cotizaciones o descuentos.

create table if not exists public.worker_salary_references (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  pay_type text not null check (pay_type in ('monthly', 'daily', 'hourly')),
  gross_amount numeric(12,2) not null check (gross_amount >= 0),
  currency char(3) not null default 'EUR' check (currency = 'EUR'),
  valid_from date not null,
  valid_to date,
  version integer not null default 1 check (version > 0),
  observations text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  constraint worker_salary_reference_dates check (valid_to is null or valid_to >= valid_from),
  constraint worker_salary_reference_org_worker_fk foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict,
  unique (worker_id, version)
);

create index if not exists worker_salary_references_worker_idx
  on public.worker_salary_references(worker_id, valid_from desc);

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.worker_salary_references'::regclass
      and conname = 'worker_salary_reference_no_overlap'
  ) then
    alter table public.worker_salary_references add constraint worker_salary_reference_no_overlap
      exclude using gist (
        worker_id with =,
        daterange(valid_from, coalesce(valid_to, 'infinity'::date), '[]') with &&
      );
  end if;
end;
$$;

create table if not exists public.worker_salary_reference_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  salary_reference_id uuid not null references public.worker_salary_references(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null check (action in ('created')),
  reason text not null,
  occurred_at timestamptz not null default now()
);

alter table public.monthly_control_adjustments
  add column if not exists adjustment_type text not null default 'increase'
    check (adjustment_type in ('informational', 'increase', 'decrease'));
alter table public.monthly_control_adjustments
  add column if not exists participates_in_estimate boolean not null default true;

alter table public.worker_salary_references enable row level security;
alter table public.worker_salary_reference_audit_log enable row level security;

drop policy if exists worker_salary_references_read on public.worker_salary_references;
create policy worker_salary_references_read on public.worker_salary_references
  for select to authenticated using (
    public.is_organization_owner(organization_id)
    or public.has_worker_capability(organization_id, 'payroll_documents_read')
    or public.has_worker_capability(organization_id, 'payroll_documents_manage')
  );

drop policy if exists worker_salary_references_insert on public.worker_salary_references;
create policy worker_salary_references_insert on public.worker_salary_references
  for insert to authenticated with check (
    (public.is_organization_owner(organization_id)
      or public.has_worker_capability(organization_id, 'payroll_documents_manage'))
    and created_by = auth.uid()
  );

drop policy if exists worker_salary_reference_audit_read on public.worker_salary_reference_audit_log;
create policy worker_salary_reference_audit_read on public.worker_salary_reference_audit_log
  for select to authenticated using (
    public.is_organization_owner(organization_id)
    or public.has_worker_capability(organization_id, 'payroll_documents_manage')
  );

revoke all on public.worker_salary_references,
  public.worker_salary_reference_audit_log from anon, authenticated;
grant select, insert on public.worker_salary_references to authenticated;
grant select on public.worker_salary_reference_audit_log to authenticated;

create or replace function public.audit_worker_salary_reference()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  insert into public.worker_salary_reference_audit_log
    (organization_id, worker_id, salary_reference_id, actor_id, action, reason)
  values
    (new.organization_id, new.worker_id, new.id, auth.uid(), 'created',
      coalesce(nullif(trim(new.observations), ''), 'Referencia salarial creada'));
  return new;
end;
$$;
alter function public.audit_worker_salary_reference() owner to postgres;
revoke all on function public.audit_worker_salary_reference() from public, anon, authenticated;
drop trigger if exists worker_salary_reference_audit_after_insert on public.worker_salary_references;
create trigger worker_salary_reference_audit_after_insert
  after insert on public.worker_salary_references
  for each row execute function public.audit_worker_salary_reference();

create or replace function public.get_monthly_control_estimate(p_draft_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  d public.monthly_control_drafts;
  r public.worker_salary_references;
  ref_count integer;
  overlap_count integer;
  adjustment_total numeric(14,2) := 0;
  components jsonb := '[]'::jsonb;
  v_user uuid := auth.uid();
  v_total numeric(14,2);
begin
  if v_user is null then
    raise insufficient_privilege using message = 'Se requiere una sesión autenticada.';
  end if;

  select * into d from public.monthly_control_drafts where id = p_draft_id;
  if not found then
    raise no_data_found using message = 'Borrador no encontrado.';
  end if;
  if not (public.is_organization_owner(d.organization_id)
      or public.has_worker_capability(d.organization_id, 'payroll_documents_read')
      or public.has_worker_capability(d.organization_id, 'payroll_documents_manage')) then
    raise insufficient_privilege using message = 'Se requiere capacidad salarial.';
  end if;

  select count(*) into ref_count
  from public.worker_salary_references s
  where s.worker_id = d.worker_id
    and s.valid_from <= d.period_start
    and (s.valid_to is null or s.valid_to >= d.period_end);

  select count(*) into overlap_count
  from public.worker_salary_references s
  where s.worker_id = d.worker_id
    and s.valid_from <= d.period_end
    and (s.valid_to is null or s.valid_to >= d.period_start);

  if ref_count <> 1 or overlap_count <> 1 then
    return jsonb_build_object(
      'available', false,
      'label', 'Estimación no disponible — requiere revisión',
      'reason', case when ref_count = 0 then 'No existe una referencia salarial que cubra todo el periodo.'
                     else 'Existen varias vigencias salariales para el periodo.' end,
      'currency', 'EUR',
      'components', components,
      'adjustments', '[]'::jsonb
    );
  end if;

  select * into r from public.worker_salary_references s
  where s.worker_id = d.worker_id
    and s.valid_from <= d.period_start
    and (s.valid_to is null or s.valid_to >= d.period_end)
  order by s.version desc limit 1;

  if r.pay_type <> 'monthly' then
    return jsonb_build_object(
      'available', false,
      'label', 'Estimación no disponible — requiere revisión',
      'reason', 'Las tarifas diarias u horarias necesitan días u horas retribuibles validados explícitamente.',
      'currency', r.currency,
      'reference', jsonb_build_object('pay_type', r.pay_type, 'gross_amount', r.gross_amount, 'version', r.version, 'valid_from', r.valid_from, 'valid_to', r.valid_to),
      'components', components,
      'adjustments', '[]'::jsonb
    );
  end if;

  components := jsonb_build_array(jsonb_build_object(
    'label', 'Salario bruto contractual de referencia',
    'amount', r.gross_amount,
    'origin', 'contract',
    'version', r.version,
    'valid_from', r.valid_from,
    'valid_to', r.valid_to
  ));

  select coalesce(sum(case when a.adjustment_type = 'decrease' then -a.amount else a.amount end), 0),
         coalesce(jsonb_agg(jsonb_build_object(
           'label', a.label, 'amount', a.amount, 'type', a.adjustment_type,
           'origin', 'manual', 'reason', a.reason, 'created_at', a.created_at
         ) order by a.created_at), '[]'::jsonb)
    into adjustment_total, components
  from public.monthly_control_adjustments a
  where a.draft_id = d.id and a.participates_in_estimate and a.adjustment_type <> 'informational';

  components := jsonb_build_array(jsonb_build_object(
    'label', 'Salario bruto contractual de referencia', 'amount', r.gross_amount,
    'origin', 'contract', 'version', r.version, 'valid_from', r.valid_from, 'valid_to', r.valid_to
  )) || coalesce(components, '[]'::jsonb);
  v_total := round(r.gross_amount + adjustment_total, 2);

  return jsonb_build_object(
    'available', true,
    'label', 'BORRADOR INTERNO — NO ES UNA NÓMINA',
    'currency', r.currency,
    'pay_type', r.pay_type,
    'reference_amount', r.gross_amount,
    'adjustment_total', adjustment_total,
    'orientative_total', v_total,
    'components', components,
    'calculated_at', now(),
    'source_version', r.version
  );
end;
$$;
alter function public.get_monthly_control_estimate(uuid) owner to postgres;
revoke all on function public.get_monthly_control_estimate(uuid) from public, anon;
grant execute on function public.get_monthly_control_estimate(uuid) to authenticated;

create or replace function public.add_monthly_control_estimate_adjustment(
  p_draft_id uuid,
  p_label text,
  p_amount numeric,
  p_adjustment_type text,
  p_participates_in_estimate boolean,
  p_reason text
)
returns public.monthly_control_adjustments
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  d public.monthly_control_drafts;
  a public.monthly_control_adjustments;
  v_user uuid := auth.uid();
begin
  select * into d from public.monthly_control_drafts where id = p_draft_id for update;
  if not found or not (public.is_organization_owner(d.organization_id)
      or public.has_worker_capability(d.organization_id, 'payroll_documents_manage')) then
    raise insufficient_privilege using message = 'Se requiere capacidad salarial.';
  end if;
  if p_adjustment_type not in ('informational', 'increase', 'decrease') then
    raise invalid_parameter_value using message = 'Tipo de ajuste no válido.';
  end if;
  if p_label is null or length(trim(p_label)) not between 1 and 120
      or p_reason is null or length(trim(p_reason)) not between 3 and 500 then
    raise invalid_parameter_value using message = 'El ajuste requiere descripción y motivo.';
  end if;
  if p_participates_in_estimate and p_adjustment_type = 'informational' then
    raise invalid_parameter_value using message = 'Un ajuste informativo no puede participar en la estimación.';
  end if;
  insert into public.monthly_control_adjustments
    (draft_id, organization_id, worker_id, label, amount, reason, adjustment_type, participates_in_estimate, created_by)
  values (d.id, d.organization_id, d.worker_id, trim(p_label), p_amount, trim(p_reason), p_adjustment_type, p_participates_in_estimate, v_user)
  returning * into a;
  update public.monthly_control_drafts
    set revision = revision + 1,
        status = case when status in ('reviewed','ready_for_sage') then 'needs_review' else status end,
        updated_by = v_user, updated_at = now()
    where id = d.id;
  insert into public.monthly_control_audit_log
    (organization_id, worker_id, draft_id, actor_id, action, previous_status, next_status, previous_revision, next_revision, reason, source_fingerprint)
  values (d.organization_id, d.worker_id, d.id, v_user, 'adjustment_added', d.status,
    case when d.status in ('reviewed','ready_for_sage') then 'needs_review' else d.status end,
    d.revision, d.revision + 1, p_reason, d.source_fingerprint);
  return a;
end;
$$;
alter function public.add_monthly_control_estimate_adjustment(uuid,text,numeric,text,boolean,text) owner to postgres;
revoke all on function public.add_monthly_control_estimate_adjustment(uuid,text,numeric,text,boolean,text) from public, anon;
grant execute on function public.add_monthly_control_estimate_adjustment(uuid,text,numeric,text,boolean,text) to authenticated;

\n