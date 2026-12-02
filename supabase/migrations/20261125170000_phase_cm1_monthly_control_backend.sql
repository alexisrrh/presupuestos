-- CM-1: backend del Control mensual.
-- No calcula nóminas ni modifica work_sessions; prepara un resumen auditable.

create table if not exists public.monthly_control_drafts (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  period_start date not null,
  period_end date not null,
  status text not null default 'draft' check (status in ('draft','pending_review','reviewed','ready_for_sage','needs_review')),
  revision integer not null default 1 check (revision > 0),
  source_fingerprint text not null,
  prepared_summary jsonb not null default '{}'::jsonb,
  observations text,
  created_by uuid not null references auth.users(id),
  updated_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (period_end = (period_start + interval '1 month - 1 day')::date),
  constraint monthly_control_drafts_org_worker_fk foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict,
  unique (organization_id, worker_id, period_start)
);

create index if not exists monthly_control_drafts_period_idx
  on public.monthly_control_drafts(organization_id, period_start, status);

create table if not exists public.monthly_control_adjustments (
  id uuid primary key default gen_random_uuid(),
  draft_id uuid not null references public.monthly_control_drafts(id) on delete restrict,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  label text not null check (length(trim(label)) between 1 and 120),
  amount numeric(12,2) not null,
  reason text not null check (length(trim(reason)) between 3 and 500),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  constraint monthly_control_adjustments_org_worker_fk foreign key (worker_id, organization_id)
    references public.workers(id, organization_id) on delete restrict
);

create index if not exists monthly_control_adjustments_draft_idx
  on public.monthly_control_adjustments(draft_id, created_at);

create table if not exists public.monthly_control_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  draft_id uuid not null references public.monthly_control_drafts(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null check (action in ('prepared','submitted','reviewed','ready_for_sage','stale_detected','adjustment_added')),
  previous_status text,
  next_status text,
  previous_revision integer,
  next_revision integer,
  reason text,
  source_fingerprint text,
  occurred_at timestamptz not null default now()
);

create index if not exists monthly_control_audit_draft_idx
  on public.monthly_control_audit_log(draft_id, occurred_at desc);

create or replace function priteca_private.monthly_control_source_fingerprint(
  p_worker_id uuid,
  p_period_start date,
  p_period_end date
)
returns text
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select md5(
    coalesce((select jsonb_agg(to_jsonb(s) order by s.id)::text from public.work_sessions s
      where s.worker_id = p_worker_id
        and s.clock_in_at < (p_period_end + 1)::timestamp at time zone 'Europe/Madrid'
        and coalesce(s.clock_out_at, s.clock_in_at) >= p_period_start::timestamp at time zone 'Europe/Madrid'), '[]')
    || coalesce((select jsonb_agg(to_jsonb(r) order by r.id)::text from public.work_session_correction_requests r
      where r.worker_id = p_worker_id
        and r.created_at < (p_period_end + 1)::timestamp at time zone 'Europe/Madrid'), '[]')
    || coalesce((select jsonb_agg(to_jsonb(e) order by e.id)::text from public.worker_employment_records e
      where e.worker_id = p_worker_id
        and e.valid_from <= p_period_end
        and (e.valid_to is null or e.valid_to >= p_period_start)), '[]')
  );
$$;

alter function priteca_private.monthly_control_source_fingerprint(uuid,date,date) owner to postgres;
revoke all on function priteca_private.monthly_control_source_fingerprint(uuid,date,date) from public, anon, authenticated;

create or replace function priteca_private.prepare_monthly_control_impl(
  p_period_start date,
  p_worker_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_start date := date_trunc('month', p_period_start)::date;
  v_end date := (date_trunc('month', p_period_start) + interval '1 month - 1 day')::date;
  v_user uuid := auth.uid();
  v_workers jsonb := '[]'::jsonb;
  v_card jsonb;
  v_summary jsonb;
  v_org uuid;
  v_fp text;
  v_draft public.monthly_control_drafts;
  v_old_status text;
  v_old_revision integer;
  v_old_fp text;
  v_attention integer := 0;
begin
  if v_user is null then
    raise insufficient_privilege using message = 'Se requiere una sesión autenticada.';
  end if;
  if p_period_start is null or p_period_start <> v_start then
    raise invalid_parameter_value using message = 'El periodo debe comenzar el primer día del mes.';
  end if;

  for v_org in
    select distinct m.organization_id
    from public.organization_members m
    where m.user_id = v_user and m.is_active and m.role in ('owner','admin')
  loop
    for v_card in
      select jsonb_build_object(
        'worker_id', w.id,
        'organization_id', w.organization_id,
        'employee_code', w.employee_code,
        'first_name', w.first_name,
        'last_name', w.last_name,
        'position', w.position,
        'period_start', v_start,
        'period_end', v_end,
        'days_with_activity', coalesce((select count(distinct (s.clock_in_at at time zone 'Europe/Madrid')::date) from public.work_sessions s where s.worker_id=w.id and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and coalesce(s.clock_out_at,s.clock_in_at) >= v_start::timestamp at time zone 'Europe/Madrid' and s.status <> 'voided'),0),
        'registered_seconds', coalesce((select sum(extract(epoch from (s.clock_out_at-s.clock_in_at))) from public.work_sessions s where s.worker_id=w.id and s.status='closed' and s.clock_out_at is not null and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and s.clock_out_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'open_sessions', coalesce((select count(*) from public.work_sessions s where s.worker_id=w.id and s.status='open' and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and s.clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'incomplete_sessions', coalesce((select count(*) from public.work_sessions s where s.worker_id=w.id and s.status <> 'voided' and s.clock_out_at is null and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and s.clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'pending_corrections', coalesce((select count(*) from public.work_session_correction_requests r where r.worker_id=w.id and r.status='pending' and r.created_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and r.created_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'approved_corrections', coalesce((select count(*) from public.work_session_correction_requests r where r.worker_id=w.id and r.status='approved' and r.created_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and r.created_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'contract', (select jsonb_build_object('id',e.id,'contract_type',e.contract_type,'contractual_hours',e.contractual_hours,'collective_agreement',e.collective_agreement,'professional_category',e.professional_category,'valid_from',e.valid_from,'valid_to',e.valid_to) from public.worker_employment_records e where e.worker_id=w.id and e.valid_from <= v_end and (e.valid_to is null or e.valid_to >= v_start) order by e.valid_from desc limit 1),
        'contract_available', exists(select 1 from public.worker_employment_records e where e.worker_id=w.id and e.valid_from <= v_end and (e.valid_to is null or e.valid_to >= v_start)),
        'days_without_clocking', null,
        'days_without_clocking_status', 'not_determinable_without_work_calendar',
        'estimation_available', false,
        'estimation_reason', 'No hay salario o tarifa configurada; CM-1 no calcula nóminas.',
        'sources', jsonb_build_array('fichaje','correccion','contrato'),
        'priority', case when exists(select 1 from public.work_sessions s where s.worker_id=w.id and s.status='open' and s.clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid' and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid') or exists(select 1 from public.work_session_correction_requests r where r.worker_id=w.id and r.status='pending' and r.created_at >= v_start::timestamp at time zone 'Europe/Madrid' and r.created_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid') then 'needs_review' else 'ready' end
      )
      from public.workers w
      where w.organization_id=v_org and (p_worker_id is null or w.id=p_worker_id)
        and exists(select 1 from public.organization_members m where m.organization_id=w.organization_id and m.user_id=v_user and m.is_active and m.role in ('owner','admin'))
    loop
      v_fp := priteca_private.monthly_control_source_fingerprint((v_card->>'worker_id')::uuid,v_start,v_end);
      select d.status,d.revision,d.source_fingerprint into v_old_status,v_old_revision,v_old_fp
      from public.monthly_control_drafts d where d.organization_id=v_org and d.worker_id=(v_card->>'worker_id')::uuid and d.period_start=v_start for update;
      insert into public.monthly_control_drafts(organization_id,worker_id,period_start,period_end,status,revision,source_fingerprint,prepared_summary,created_by,updated_by)
      values(v_org,(v_card->>'worker_id')::uuid,v_start,v_end,'draft',1,v_fp,v_card,v_user,v_user)
      on conflict (organization_id,worker_id,period_start) do update set
        period_end=excluded.period_end,
        source_fingerprint=excluded.source_fingerprint,
        prepared_summary=excluded.prepared_summary,
        revision=case when monthly_control_drafts.source_fingerprint <> excluded.source_fingerprint then monthly_control_drafts.revision+1 else monthly_control_drafts.revision end,
        status=case when monthly_control_drafts.status in ('reviewed','ready_for_sage') and monthly_control_drafts.source_fingerprint <> excluded.source_fingerprint then 'needs_review' else monthly_control_drafts.status end,
        updated_by=excluded.updated_by,
        updated_at=now()
      returning * into v_draft;
      if v_old_status is null then
        insert into public.monthly_control_audit_log(organization_id,worker_id,draft_id,actor_id,action,next_status,next_revision,reason,source_fingerprint) values(v_org,v_draft.worker_id,v_draft.id,v_user,'prepared',v_draft.status,v_draft.revision,'Preparación automática del resumen mensual',v_fp);
      elsif v_old_fp <> v_fp and v_old_status in ('reviewed','ready_for_sage') then
        insert into public.monthly_control_audit_log(organization_id,worker_id,draft_id,actor_id,action,previous_status,next_status,previous_revision,next_revision,reason,source_fingerprint) values(v_org,v_draft.worker_id,v_draft.id,v_user,'stale_detected',v_old_status,v_draft.status,v_old_revision,v_draft.revision,'Los datos de origen cambiaron después de la revisión',v_fp);
      end if;
      v_card := v_card || jsonb_build_object('draft_id',v_draft.id,'draft_status',v_draft.status,'draft_revision',v_draft.revision,'observations',v_draft.observations,'source_fingerprint',v_draft.source_fingerprint);
      v_workers := v_workers || jsonb_build_array(v_card);
      if v_draft.status in ('needs_review','pending_review') or v_card->>'priority'='needs_review' then v_attention := v_attention + 1; end if;
    end loop;
  end loop;
  if jsonb_array_length(v_workers)=0 then
    raise insufficient_privilege using message='No hay trabajadores autorizados para este periodo.';
  end if;
  return jsonb_build_object('period_start',v_start,'period_end',v_end,'workers',v_workers,'requires_attention_count',v_attention,'contract_version','cm1.monthly-control.v1');
end;
$$;

alter function priteca_private.prepare_monthly_control_impl(date,uuid) owner to postgres;
revoke all on function priteca_private.prepare_monthly_control_impl(date,uuid) from public, anon, authenticated;

create or replace function public.prepare_monthly_control(p_period_start date, p_worker_id uuid default null)
returns jsonb language sql security definer set search_path = public, auth, pg_temp
as $$ select priteca_private.prepare_monthly_control_impl(p_period_start,p_worker_id); $$;
alter function public.prepare_monthly_control(date,uuid) owner to postgres;
revoke all on function public.prepare_monthly_control(date,uuid) from public, anon;
grant execute on function public.prepare_monthly_control(date,uuid) to authenticated;

create or replace function priteca_private.transition_monthly_control_impl(p_draft_id uuid,p_expected_revision integer,p_action text,p_observations text default null)
returns public.monthly_control_drafts language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare d public.monthly_control_drafts; v_user uuid:=auth.uid(); v_next text; v_prev_status text; v_prev_revision integer; v_current_fp text;
begin
  if v_user is null then raise insufficient_privilege; end if;
  select * into d from public.monthly_control_drafts where id=p_draft_id for update;
  if not found or not exists(select 1 from public.organization_members m where m.organization_id=d.organization_id and m.user_id=v_user and m.is_active and m.role in ('owner','admin')) then raise insufficient_privilege; end if;
  if d.revision <> p_expected_revision then raise serialization_failure using message='El borrador está desactualizado.'; end if;
  v_prev_status := d.status;
  v_prev_revision := d.revision;
  if p_action in ('review','ready_for_sage') then
    v_current_fp := priteca_private.monthly_control_source_fingerprint(d.worker_id,d.period_start,d.period_end);
    if v_current_fp <> d.source_fingerprint then
      update public.monthly_control_drafts set status='needs_review',revision=revision+1,updated_by=v_user,updated_at=now() where id=d.id returning * into d;
      insert into public.monthly_control_audit_log(organization_id,worker_id,draft_id,actor_id,action,previous_status,next_status,previous_revision,next_revision,reason,source_fingerprint) values(d.organization_id,d.worker_id,d.id,v_user,'stale_detected',v_prev_status,d.status,v_prev_revision,d.revision,'Los datos de origen cambiaron antes de confirmar la revisión',v_current_fp);
      raise serialization_failure using message='Los datos de origen cambiaron; el borrador requiere nueva revisión.';
    end if;
  end if;
  v_next:=case p_action when 'submit' then 'pending_review' when 'review' then 'reviewed' when 'ready_for_sage' then 'ready_for_sage' else null end;
  if v_next is null then raise invalid_parameter_value using message='Transición no válida.'; end if;
  if p_action='ready_for_sage' and not (public.is_organization_owner(d.organization_id) or public.has_worker_capability(d.organization_id,'payroll_documents_manage')) then raise insufficient_privilege using message='Se requiere capacidad salarial.'; end if;
  if p_action='review' and d.status not in ('pending_review','needs_review') then raise invalid_parameter_value using message='El borrador no está pendiente de revisión.'; end if;
  if p_action='ready_for_sage' and d.status <> 'reviewed' then raise invalid_parameter_value using message='El borrador debe estar revisado.'; end if;
  update public.monthly_control_drafts set status=v_next,revision=revision+1,observations=coalesce(p_observations,observations),updated_by=v_user,updated_at=now() where id=d.id returning * into d;
  insert into public.monthly_control_audit_log(organization_id,worker_id,draft_id,actor_id,action,previous_status,next_status,previous_revision,next_revision,reason,source_fingerprint) values(d.organization_id,d.worker_id,d.id,v_user,case p_action when 'submit' then 'submitted' when 'review' then 'reviewed' else 'ready_for_sage' end,v_prev_status,d.status,v_prev_revision,d.revision,coalesce(p_observations,'Cambio de estado'),d.source_fingerprint);
  return d;
end; $$;
alter function priteca_private.transition_monthly_control_impl(uuid,integer,text,text) owner to postgres;
revoke all on function priteca_private.transition_monthly_control_impl(uuid,integer,text,text) from public, anon, authenticated;

create or replace function public.submit_monthly_control_for_review(p_draft_id uuid,p_expected_revision integer,p_observations text default null) returns public.monthly_control_drafts language sql security definer set search_path=public,auth,pg_temp as $$ select priteca_private.transition_monthly_control_impl(p_draft_id,p_expected_revision,'submit',p_observations); $$;
create or replace function public.review_monthly_control(p_draft_id uuid,p_expected_revision integer,p_observations text default null) returns public.monthly_control_drafts language sql security definer set search_path=public,auth,pg_temp as $$ select priteca_private.transition_monthly_control_impl(p_draft_id,p_expected_revision,'review',p_observations); $$;
create or replace function public.mark_monthly_control_ready_for_sage(p_draft_id uuid,p_expected_revision integer,p_observations text default null) returns public.monthly_control_drafts language sql security definer set search_path=public,auth,pg_temp as $$ select priteca_private.transition_monthly_control_impl(p_draft_id,p_expected_revision,'ready_for_sage',p_observations); $$;

revoke all on function public.submit_monthly_control_for_review(uuid,integer,text),public.review_monthly_control(uuid,integer,text),public.mark_monthly_control_ready_for_sage(uuid,integer,text) from public,anon;
grant execute on function public.submit_monthly_control_for_review(uuid,integer,text),public.review_monthly_control(uuid,integer,text),public.mark_monthly_control_ready_for_sage(uuid,integer,text) to authenticated;

create or replace function public.add_monthly_control_adjustment(p_draft_id uuid,p_label text,p_amount numeric,p_reason text)
returns public.monthly_control_adjustments language plpgsql security definer set search_path=public,auth,pg_temp as $$
declare d public.monthly_control_drafts; a public.monthly_control_adjustments; v_user uuid:=auth.uid();
begin
 select * into d from public.monthly_control_drafts where id=p_draft_id for update;
 if not found or not (public.is_organization_owner(d.organization_id) or public.has_worker_capability(d.organization_id,'payroll_documents_manage')) then raise insufficient_privilege using message='Se requiere capacidad salarial.'; end if;
 if p_amount is null or p_label is null or length(trim(p_label))=0 or p_reason is null or length(trim(p_reason))<3 then raise invalid_parameter_value using message='Ajuste inválido.'; end if;
 insert into public.monthly_control_adjustments(draft_id,organization_id,worker_id,label,amount,reason,created_by) values(d.id,d.organization_id,d.worker_id,trim(p_label),p_amount,trim(p_reason),v_user) returning * into a;
 update public.monthly_control_drafts set revision=revision+1,status=case when status in ('reviewed','ready_for_sage') then 'needs_review' else status end,updated_by=v_user,updated_at=now() where id=d.id;
 insert into public.monthly_control_audit_log(organization_id,worker_id,draft_id,actor_id,action,previous_status,next_status,previous_revision,next_revision,reason,source_fingerprint) values(d.organization_id,d.worker_id,d.id,v_user,'adjustment_added',d.status,(select status from public.monthly_control_drafts where id=d.id),d.revision,d.revision+1,p_reason,(select source_fingerprint from public.monthly_control_drafts where id=d.id));
 return a;
end; $$;
alter function public.add_monthly_control_adjustment(uuid,text,numeric,text) owner to postgres;
revoke all on function public.add_monthly_control_adjustment(uuid,text,numeric,text) from public,anon;
grant execute on function public.add_monthly_control_adjustment(uuid,text,numeric,text) to authenticated;

alter table public.monthly_control_drafts enable row level security;
alter table public.monthly_control_adjustments enable row level security;
alter table public.monthly_control_audit_log enable row level security;
drop policy if exists monthly_control_drafts_admin_read on public.monthly_control_drafts;
create policy monthly_control_drafts_admin_read on public.monthly_control_drafts for select to authenticated using (public.is_organization_admin(organization_id));
drop policy if exists monthly_control_adjustments_salary_read on public.monthly_control_adjustments;
create policy monthly_control_adjustments_salary_read on public.monthly_control_adjustments for select to authenticated using (public.is_organization_owner(organization_id) or public.has_worker_capability(organization_id,'payroll_documents_read'));
drop policy if exists monthly_control_audit_admin_read on public.monthly_control_audit_log;
create policy monthly_control_audit_admin_read on public.monthly_control_audit_log for select to authenticated using (public.is_organization_admin(organization_id));

revoke all on public.monthly_control_drafts,public.monthly_control_adjustments,public.monthly_control_audit_log from anon,authenticated;
grant select on public.monthly_control_drafts,public.monthly_control_adjustments,public.monthly_control_audit_log to authenticated;
