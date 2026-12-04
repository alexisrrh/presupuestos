-- Agrupa por fecha de jornada solicitada (Europe/Madrid), no por fecha de envío.
-- Recorta la duración de presencia al mes consultado, sin tocar las marcas.
-- Se conservan las firmas y permisos de las funciones existentes.

create index if not exists work_session_correction_requests_worker_shift_idx
  on public.work_session_correction_requests(worker_id, proposed_clock_in_at);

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
    coalesce((select jsonb_agg(to_jsonb(s) order by s.id)::text
      from public.work_sessions s
      where s.worker_id = p_worker_id
        and s.clock_in_at < (p_period_end + 1)::timestamp at time zone 'Europe/Madrid'
        and (s.clock_in_at >= p_period_start::timestamp at time zone 'Europe/Madrid'
          or s.clock_out_at > p_period_start::timestamp at time zone 'Europe/Madrid')), '[]')
    || case when exists (
      select 1 from public.work_sessions s
      where s.worker_id = p_worker_id and s.status = 'closed'
        and s.clock_in_at < (p_period_end + 1)::timestamp at time zone 'Europe/Madrid'
        and s.clock_out_at > p_period_start::timestamp at time zone 'Europe/Madrid'
        and (s.clock_in_at < p_period_start::timestamp at time zone 'Europe/Madrid'
          or s.clock_out_at > (p_period_end + 1)::timestamp at time zone 'Europe/Madrid')
    ) then '|monthly-presence-v2|' else '' end
    || coalesce((select jsonb_agg(to_jsonb(r) order by r.id)::text
      from public.work_session_correction_requests r
      where r.worker_id = p_worker_id
        and r.proposed_clock_in_at >= p_period_start::timestamp at time zone 'Europe/Madrid'
        and r.proposed_clock_in_at < (p_period_end + 1)::timestamp at time zone 'Europe/Madrid'), '[]')
    || coalesce((select jsonb_agg(to_jsonb(e) order by e.id)::text
      from public.worker_employment_records e
      where e.worker_id = p_worker_id
        and e.valid_from <= p_period_end
        and (e.valid_to is null or e.valid_to >= p_period_start)), '[]')
    || coalesce((select jsonb_agg(to_jsonb(sr) order by sr.id)::text
      from public.worker_salary_references sr
      where sr.worker_id = p_worker_id
        and sr.valid_from <= p_period_end
        and (sr.valid_to is null or sr.valid_to >= p_period_start)), '[]')
  );
$$;

alter function priteca_private.monthly_control_source_fingerprint(uuid, date, date) owner to postgres;
revoke all on function priteca_private.monthly_control_source_fingerprint(uuid, date, date) from public, anon, authenticated;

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
        'days_with_activity', coalesce((select count(distinct (s.clock_in_at at time zone 'Europe/Madrid')::date) from public.work_sessions s where s.worker_id=w.id and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and s.clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid' and s.status <> 'voided'),0),
        'registered_seconds', coalesce((
          select sum(extract(epoch from (
            least(s.clock_out_at, (v_end + 1)::timestamp at time zone 'Europe/Madrid')
            - greatest(s.clock_in_at, v_start::timestamp at time zone 'Europe/Madrid')
          )))
          from public.work_sessions s
          where s.worker_id=w.id and s.status='closed'
            and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid'
            and s.clock_out_at > v_start::timestamp at time zone 'Europe/Madrid'
        ),0),
        'open_sessions', coalesce((select count(*) from public.work_sessions s where s.worker_id=w.id and s.status='open' and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and s.clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'incomplete_sessions', coalesce((select count(*) from public.work_sessions s where s.worker_id=w.id and s.status <> 'voided' and s.clock_out_at is null and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and s.clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'pending_corrections', coalesce((select count(*) from public.work_session_correction_requests r where r.worker_id=w.id and r.status='pending' and r.proposed_clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and r.proposed_clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'approved_corrections', coalesce((select count(*) from public.work_session_correction_requests r where r.worker_id=w.id and r.status='approved' and r.proposed_clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid' and r.proposed_clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid'),0),
        'contract', (select jsonb_build_object('id',e.id,'contract_type',e.contract_type,'contractual_hours',e.contractual_hours,'collective_agreement',e.collective_agreement,'professional_category',e.professional_category,'valid_from',e.valid_from,'valid_to',e.valid_to) from public.worker_employment_records e where e.worker_id=w.id and e.valid_from <= v_end and (e.valid_to is null or e.valid_to >= v_start) order by e.valid_from desc limit 1),
        'contract_available', exists(select 1 from public.worker_employment_records e where e.worker_id=w.id and e.valid_from <= v_end and (e.valid_to is null or e.valid_to >= v_start)),
        'days_without_clocking', null,
        'days_without_clocking_status', 'not_determinable_without_work_calendar',
        'estimation_available', false,
        'estimation_reason', 'No hay salario o tarifa configurada; CM-1 no calcula nóminas.',
        'sources', jsonb_build_array('fichaje','correccion','contrato'),
        'priority', case when exists(select 1 from public.work_sessions s where s.worker_id=w.id and s.status='open' and s.clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid' and s.clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid') or exists(select 1 from public.work_session_correction_requests r where r.worker_id=w.id and r.status='pending' and r.proposed_clock_in_at >= v_start::timestamp at time zone 'Europe/Madrid' and r.proposed_clock_in_at < (v_end + 1)::timestamp at time zone 'Europe/Madrid') then 'needs_review' else 'ready' end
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
