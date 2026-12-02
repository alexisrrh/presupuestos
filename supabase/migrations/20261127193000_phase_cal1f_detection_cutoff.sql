-- CAL-1F: only classify a missing punch after the planned work period ends.
-- This remains a read-only, explainable detector; it does not create notices
-- or mutate work_sessions.
create or replace function public.detect_labor_calendar_exceptions(
  p_worker_id uuid,
  p_start_date date,
  p_end_date date
)
returns table (
  worker_id uuid,
  local_date date,
  timezone text,
  planning_status text,
  attendance_status text,
  result_status text,
  session_count integer,
  open_session_count integer,
  pending_request_count integer,
  approved_absence_count integer,
  explanation text
)
language plpgsql
security invoker
set search_path = public, auth
as $$
declare
  v_day date;
  v_timezone text;
  v_working boolean;
  v_resolution text;
  v_session_count integer;
  v_open_count integer;
  v_pending_count integer;
  v_approved_count integer;
  v_planning_status text;
  v_attendance_status text;
  v_result_status text;
  v_explanation text;
  v_latest_end timestamptz;
begin
  if p_worker_id is null or p_start_date is null or p_end_date is null
     or p_end_date < p_start_date then
    raise exception 'Trabajador e intervalo son obligatorios y válidos'
      using errcode = '22023';
  end if;

  perform 1 from public.get_effective_labor_calendar(p_worker_id, p_start_date);

  for v_day in select generate_series(p_start_date, p_end_date, interval '1 day')::date loop
    select
      max(e.timezone),
      coalesce(bool_or(e.is_working_day), false),
      case when bool_or(e.resolution_status = 'unknown_planning') then 'unknown_planning'
           when bool_or(e.resolution_status = 'multiple_segments') then 'multiple_segments'
           when bool_or(e.resolution_status = 'holiday') then 'holiday'
           when bool_or(e.resolution_status = 'rest') then 'rest'
           else 'planned' end
    into v_timezone, v_working, v_resolution
    from public.get_effective_labor_calendar(p_worker_id, v_day) e;

    select max(
      ((v_day + e.end_local) + case when e.ends_next_day then interval '1 day' else interval '0 day' end)
        at time zone e.timezone
    )
      into v_latest_end
      from public.get_effective_labor_calendar(p_worker_id, v_day) e
     where e.is_working_day
       and e.end_local is not null
       and e.timezone is not null;

    if v_timezone is null then
      v_session_count := null;
      v_open_count := null;
    else
      select count(*)::integer,
             count(*) filter (where s.status = 'open')::integer
        into v_session_count, v_open_count
        from public.work_sessions s
       where s.worker_id = p_worker_id
         and (s.clock_in_at at time zone v_timezone)::date = v_day;
    end if;

    select count(*) filter (where ar.status = 'pending')::integer,
           count(*) filter (where ar.status = 'approved')::integer
      into v_pending_count, v_approved_count
      from public.absence_requests ar
     where ar.worker_id = p_worker_id
       and v_day between ar.start_date and ar.end_date;

    if v_timezone is null or v_resolution = 'unknown_planning' then
      v_planning_status := 'unknown_planning';
      v_attendance_status := 'not_determinable';
      v_result_status := case when v_pending_count > 0 then 'pending_request' else 'unknown_planning' end;
      v_explanation := 'No existe una regla de planificación suficiente; no se infiere obligación ni ausencia.';
    elsif v_pending_count > 0 then
      v_planning_status := v_resolution;
      v_attendance_status := case when v_session_count = 0 then 'no_punch' when v_open_count > 0 then 'incomplete' else 'recorded' end;
      v_result_status := 'pending_request';
      v_explanation := 'Existe una solicitud pendiente; no altera las horas registradas ni computables.';
    elsif v_approved_count > 0 and v_session_count = 0 then
      v_planning_status := v_resolution;
      v_attendance_status := 'no_punch';
      v_result_status := 'approved_absence';
      v_explanation := 'Existe una ausencia aprobada; el efecto laboral debe resolverse según las reglas aprobadas.';
    elsif not v_working and v_session_count = 0 then
      v_planning_status := v_resolution;
      v_attendance_status := 'no_punch';
      v_result_status := v_resolution;
      v_explanation := 'La planificación indica descanso o festivo; no se clasifica como ausencia injustificada.';
    elsif v_session_count = 0 and v_latest_end is not null and now() < v_latest_end then
      v_planning_status := v_resolution;
      v_attendance_status := 'not_started';
      v_result_status := 'planned';
      v_explanation := 'La jornada todavía no ha terminado; no se emite una incidencia por fichaje ausente.';
    elsif v_session_count = 0 then
      v_planning_status := v_resolution;
      v_attendance_status := 'no_punch';
      v_result_status := 'no_punch';
      v_explanation := 'Día planificado sin tramo registrado tras finalizar el horario; requiere revisión y no genera descuento automático.';
    elsif v_open_count > 0 then
      v_planning_status := v_resolution;
      v_attendance_status := 'incomplete';
      v_result_status := 'incomplete';
      v_explanation := 'Existe una jornada abierta; requiere revisión.';
    else
      v_planning_status := v_resolution;
      v_attendance_status := 'complete';
      v_result_status := 'complete';
      v_explanation := 'Existe al menos un tramo cerrado en un día planificado.';
    end if;

    return query select p_worker_id, v_day, v_timezone, v_planning_status,
      v_attendance_status, v_result_status, v_session_count, v_open_count,
      v_pending_count, v_approved_count, v_explanation;
  end loop;
end;
$$;

revoke all on function public.detect_labor_calendar_exceptions(uuid, date, date) from public, anon;
grant execute on function public.detect_labor_calendar_exceptions(uuid, date, date) to authenticated;
