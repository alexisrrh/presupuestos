-- An earlier entry is declared and audited in the same transaction as the
-- server-timed punch. Only approval affects the official entry and payroll.
begin;

alter table public.work_session_correction_requests
  add column declared_entry_recorded_at timestamptz,
  add column declared_exit_recorded_at timestamptz,
  add constraint work_session_correction_declared_entry_check
  check (declared_entry_recorded_at is null or (
    kind = 'entry_forgotten' and work_session_id is not null
    and proposed_clock_out_at is null and proposed_clock_in_at < declared_entry_recorded_at
  )),
  add constraint work_session_correction_declared_exit_check
  check (declared_exit_recorded_at is null or (
    kind = 'exit_forgotten' and work_session_id is not null and declared_entry_recorded_at is null
    and proposed_clock_out_at is not null and proposed_clock_out_at < declared_exit_recorded_at
  ));

create function priteca_private.declared_entry_overlaps(
  p_worker_id uuid, p_except_id uuid, p_from timestamptz, p_to timestamptz
) returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.work_sessions s
    where s.worker_id = p_worker_id and s.id is distinct from p_except_id
      and s.status in ('open', 'closed')
      and s.clock_in_at < p_to
      and coalesce(s.clock_out_at, 'infinity'::timestamptz) > p_from
  );
$$;
revoke all on function priteca_private.declared_entry_overlaps(uuid,uuid,timestamptz,timestamptz) from public, anon, authenticated;

create function public.clock_in_with_declared_entry(p_started_at timestamptz, p_reason text)
returns public.work_session_transition_result
language plpgsql security definer set search_path = '' as $$
declare
  v_actor uuid := auth.uid();
  v_worker public.workers;
  v_punch public.work_session_transition_result;
  v_request public.work_session_correction_requests;
  v_now timestamptz;
  v_reason text := btrim(coalesce(p_reason, ''));
begin
  if v_actor is null then raise exception 'No autorizado.' using errcode = '42501'; end if;
  select * into v_worker from priteca_private.current_active_worker_for_session();
  v_now := clock_timestamp();
  if p_started_at is null or not isfinite(p_started_at)
     or p_started_at >= date_trunc('minute', v_now)
     or (p_started_at at time zone 'Europe/Madrid')::date <> (v_now at time zone 'Europe/Madrid')::date
     or char_length(v_reason) not between 3 and 500 then
    raise exception 'Indica una hora anterior de hoy y un motivo.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.work_sessions where worker_id = v_worker.id and status = 'open')
     and priteca_private.declared_entry_overlaps(v_worker.id, null, p_started_at, v_now) then
    raise exception 'Ya existe una jornada que coincide con la hora indicada.' using errcode = '22023';
  end if;

  v_punch := priteca_private.clock_in_current_worker_impl();
  if not v_punch.accepted then return v_punch; end if;
  if (v_punch.occurred_at at time zone 'Europe/Madrid')::date <>
     (p_started_at at time zone 'Europe/Madrid')::date then
    raise exception 'El día cambió antes de registrar la entrada.' using errcode = '22023';
  end if;
  insert into public.work_session_correction_requests (
    organization_id, worker_id, work_session_id, requester_id, kind,
    proposed_clock_in_at, reason, expected_session_revision, declared_entry_recorded_at
  ) values (v_worker.organization_id, v_worker.id, v_punch.work_session_id, v_actor, 'entry_forgotten',
    p_started_at, v_reason, v_punch.revision, v_punch.occurred_at)
  returning * into v_request;
  insert into public.work_session_correction_request_audit_log
    (request_id, organization_id, worker_id, actor_id, action, previous_status, next_status, reason)
  values (v_request.id, v_worker.organization_id, v_worker.id, v_actor, 'submitted', null, 'pending', v_reason);
  return v_punch;
end;
$$;
revoke all on function public.clock_in_with_declared_entry(timestamptz,text) from public, anon;
grant execute on function public.clock_in_with_declared_entry(timestamptz,text) to authenticated;

create function public.clock_out_with_declared_exit(p_ended_at timestamptz, p_reason text)
returns public.work_session_transition_result
language plpgsql security definer set search_path = '' as $$
declare
  v_actor uuid := auth.uid();
  v_worker public.workers;
  v_session public.work_sessions;
  v_punch public.work_session_transition_result;
  v_request public.work_session_correction_requests;
  v_start timestamptz;
  v_now timestamptz;
  v_reason text := btrim(coalesce(p_reason, ''));
begin
  if v_actor is null then raise exception 'No autorizado.' using errcode = '42501'; end if;
  select * into v_worker from priteca_private.current_active_worker_for_session();
  v_now := clock_timestamp();
  if p_ended_at is null or not isfinite(p_ended_at)
     or p_ended_at >= date_trunc('minute', v_now)
     or (p_ended_at at time zone 'Europe/Madrid')::date <> (v_now at time zone 'Europe/Madrid')::date
     or char_length(v_reason) not between 3 and 500 then
    raise exception 'Indica una hora anterior de hoy y un motivo.' using errcode = '22023';
  end if;
  select * into v_session from public.work_sessions where worker_id = v_worker.id and status = 'open' for update;
  if not found then return priteca_private.clock_out_current_worker_impl(); end if;

  select coalesce(min(proposed_clock_in_at), v_session.clock_in_at) into v_start
  from public.work_session_correction_requests
  where worker_id = v_worker.id and work_session_id = v_session.id and status = 'pending'
    and declared_entry_recorded_at = v_session.clock_in_at;
  if p_ended_at < v_start then
    raise exception 'La salida no puede ser anterior a la entrada.' using errcode = '22023';
  end if;
  v_punch := priteca_private.clock_out_current_worker_impl();
  if not v_punch.accepted then return v_punch; end if;
  if (v_punch.occurred_at at time zone 'Europe/Madrid')::date <>
     (p_ended_at at time zone 'Europe/Madrid')::date then
    raise exception 'El día cambió antes de registrar la salida.' using errcode = '22023';
  end if;
  insert into public.work_session_correction_requests (
    organization_id, worker_id, work_session_id, requester_id, kind,
    proposed_clock_in_at, proposed_clock_out_at, reason, expected_session_revision, declared_exit_recorded_at
  ) values (v_worker.organization_id, v_worker.id, v_punch.work_session_id, v_actor, 'exit_forgotten',
    v_start, p_ended_at, v_reason, v_punch.revision, v_punch.occurred_at)
  returning * into v_request;
  insert into public.work_session_correction_request_audit_log
    (request_id, organization_id, worker_id, actor_id, action, previous_status, next_status, reason)
  values (v_request.id, v_worker.organization_id, v_worker.id, v_actor, 'submitted', null, 'pending', v_reason);
  return v_punch;
end;
$$;
revoke all on function public.clock_out_with_declared_exit(timestamptz,text) from public, anon;
grant execute on function public.clock_out_with_declared_exit(timestamptz,text) to authenticated;

create or replace function public.resolve_work_session_correction_request(
  p_request_id uuid,
  p_expected_revision integer,
  p_decision text,
  p_resolution_reason text
)
returns public.work_session_correction_requests
language plpgsql security definer
set search_path = pg_catalog, public, auth, priteca_private
as $$
declare
  v_actor uuid := auth.uid();
  v_request public.work_session_correction_requests;
  v_session public.work_sessions;
  v_before jsonb;
  v_after jsonb;
  v_result public.work_session_correction_requests;
begin
  if v_actor is null or p_request_id is null or p_expected_revision is null
     or p_decision not in ('approved', 'rejected')
     or char_length(btrim(coalesce(p_resolution_reason, ''))) not between 3 and 500 then
    raise exception 'Resolución inválida.' using errcode = '22023';
  end if;
  select * into v_request from public.work_session_correction_requests where id = p_request_id for update;
  if not found or v_request.status <> 'pending'
     or v_request.revision <> p_expected_revision
     or not public.is_organization_admin(v_request.organization_id)
     or v_request.requester_id = v_actor then
    raise exception 'Solicitud inaccesible, desfasada o autoaprobación no permitida.' using errcode = '40001';
  end if;
  if p_decision = 'approved' then
    if v_request.declared_entry_recorded_at is not null or v_request.declared_exit_recorded_at is not null then
      -- A later normal clock-out is allowed; this approval changes only entry.
      perform 1 from public.workers where id = v_request.worker_id for update;
      select * into v_session from public.work_sessions
      where id = v_request.work_session_id and worker_id = v_request.worker_id
        and organization_id = v_request.organization_id for update;
      if not found or v_session.status not in ('open', 'closed') then
        raise exception 'La jornada ya no está disponible.' using errcode = '40001';
      end if;
      v_before := jsonb_build_object('clock_in_at', v_session.clock_in_at, 'clock_out_at', v_session.clock_out_at, 'status', v_session.status, 'revision', v_session.revision);
      if v_request.declared_entry_recorded_at is not null then
        if v_session.clock_in_at is distinct from v_request.declared_entry_recorded_at
           or v_session.clock_in_actor_id is distinct from v_request.requester_id then
          raise exception 'La entrada original cambió desde la declaración.' using errcode = '40001';
        end if;
        if priteca_private.declared_entry_overlaps(v_request.worker_id, v_session.id,
             v_request.proposed_clock_in_at, coalesce(v_session.clock_out_at, 'infinity'::timestamptz)) then
          raise exception 'La entrada declarada coincide con otra jornada.' using errcode = '40001';
        end if;
        update public.work_sessions set clock_in_at = v_request.proposed_clock_in_at
        where id = v_session.id returning * into v_session;
      else
        if v_session.status <> 'closed' or v_session.clock_out_at is distinct from v_request.declared_exit_recorded_at
           or v_session.clock_out_actor_id is distinct from v_request.requester_id then
          raise exception 'La salida original cambió desde la declaración.' using errcode = '40001';
        end if;
        if v_request.proposed_clock_out_at < v_session.clock_in_at then
          raise exception 'Revisa primero la entrada: la salida propuesta es anterior a la entrada registrada.' using errcode = '22023';
        end if;
        update public.work_sessions set clock_out_at = v_request.proposed_clock_out_at
        where id = v_session.id returning * into v_session;
      end if;
      v_after := jsonb_build_object('clock_in_at', v_session.clock_in_at, 'clock_out_at', v_session.clock_out_at, 'status', v_session.status, 'revision', v_session.revision);
      insert into public.work_session_audit_log (organization_id, worker_id, work_session_id, actor_id, action, reason, previous_values, next_values, resulting_revision)
      values (v_session.organization_id, v_session.worker_id, v_session.id, v_actor, 'admin_corrected', btrim(p_resolution_reason), v_before, v_after, v_session.revision);
    elsif v_request.work_session_id is not null then
      select * into v_session from public.work_sessions where id = v_request.work_session_id for update;
      if not found or v_session.revision is distinct from v_request.expected_session_revision then
        raise exception 'La jornada cambió desde la solicitud.' using errcode = '40001';
      end if;
      v_before := jsonb_build_object('clock_in_at', v_session.clock_in_at, 'clock_out_at', v_session.clock_out_at, 'status', v_session.status, 'revision', v_session.revision);
      update public.work_sessions set
        clock_in_at = v_request.proposed_clock_in_at,
        clock_out_at = v_request.proposed_clock_out_at,
        status = case when v_request.proposed_clock_out_at is null then 'open' else 'closed' end,
        clock_in_actor_id = coalesce(clock_in_actor_id, v_actor),
        clock_out_actor_id = case when v_request.proposed_clock_out_at is null then null else v_actor end
      where id = v_session.id returning * into v_session;
      v_after := jsonb_build_object('clock_in_at', v_session.clock_in_at, 'clock_out_at', v_session.clock_out_at, 'status', v_session.status, 'revision', v_session.revision);
      insert into public.work_session_audit_log (organization_id, worker_id, work_session_id, actor_id, action, reason, previous_values, next_values, resulting_revision)
      values (v_session.organization_id, v_session.worker_id, v_session.id, v_actor, 'admin_corrected', btrim(p_resolution_reason), v_before, v_after, v_session.revision);
    else
      insert into public.work_sessions (organization_id, worker_id, clock_in_at, clock_out_at, status, clock_in_actor_id, clock_out_actor_id)
      values (v_request.organization_id, v_request.worker_id, v_request.proposed_clock_in_at, v_request.proposed_clock_out_at, 'closed', v_actor, v_actor)
      returning * into v_session;
      insert into public.work_session_audit_log (organization_id, worker_id, work_session_id, actor_id, action, reason, resulting_revision)
      values (v_session.organization_id, v_session.worker_id, v_session.id, v_actor, 'admin_corrected', btrim(p_resolution_reason), v_session.revision);
    end if;
  end if;
  update public.work_session_correction_requests set status = p_decision, resolution_reason = btrim(p_resolution_reason), resolved_by = v_actor, resolved_at = clock_timestamp() where id = v_request.id returning * into v_result;
  insert into public.work_session_correction_request_audit_log (request_id, organization_id, worker_id, actor_id, action, previous_status, next_status, reason)
  values (v_request.id, v_request.organization_id, v_request.worker_id, v_actor, p_decision, 'pending', p_decision, btrim(p_resolution_reason));
  return v_result;
end;
$$;
alter function public.resolve_work_session_correction_request(uuid, integer, text, text) owner to postgres;
revoke all on function public.resolve_work_session_correction_request(uuid, integer, text, text) from public, anon;
grant execute on function public.resolve_work_session_correction_request(uuid, integer, text, text) to authenticated;

notify pgrst, 'reload schema';
commit;
