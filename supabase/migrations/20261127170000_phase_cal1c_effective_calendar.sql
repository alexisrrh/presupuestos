-- CAL-1C: resolve the effective planning rule for one worker/date.
-- Read-only contract: it never creates absences or changes work_sessions.
create or replace function public.get_effective_labor_calendar(
  p_worker_id uuid,
  p_local_date date
)
returns table (
  worker_id uuid,
  local_date date,
  resolution_status text,
  source text,
  assignment_id uuid,
  calendar_id uuid,
  timezone text,
  sequence_no smallint,
  is_working_day boolean,
  start_local time,
  end_local time,
  ends_next_day boolean,
  explanation text
)
language plpgsql
security invoker
set search_path = public, auth
as $$
declare
  v_assignment public.labor_calendar_assignments;
  v_calendar public.labor_calendars;
  v_exception_count integer;
  v_rule_count integer;
  v_worker_organization uuid;
begin
  if p_worker_id is null or p_local_date is null then
    raise exception 'Trabajador y fecha son obligatorios' using errcode = '22023';
  end if;

  -- Do not turn an inaccessible worker into a misleading unknown_planning
  -- result. Authorization is derived from protected membership/worker data.
  if not public.is_active_worker_owner(p_worker_id) then
    select w.organization_id into v_worker_organization
      from public.workers w
     where w.id = p_worker_id;
    if v_worker_organization is null
       or not public.can_manage_labor_calendar(v_worker_organization) then
      raise insufficient_privilege;
    end if;
  end if;

  select a.* into v_assignment
    from public.labor_calendar_assignments a
   where a.worker_id = p_worker_id
     and a.status = 'active'
     and a.valid_from <= p_local_date
     and (a.valid_to is null or a.valid_to >= p_local_date)
   order by a.valid_from desc, a.created_at desc
   limit 1;

  if not found then
    return query select p_worker_id, p_local_date, 'unknown_planning'::text,
      'none'::text, null::uuid, null::uuid, null::text, null::smallint,
      null::boolean, null::time, null::time, false,
      'No existe una asignación vigente para la fecha.'::text;
    return;
  end if;

  select c.* into v_calendar
    from public.labor_calendars c
   where c.id = v_assignment.calendar_id
     and c.organization_id = v_assignment.organization_id
     and c.status <> 'archived'
     and c.valid_from <= p_local_date
     and (c.valid_to is null or c.valid_to >= p_local_date);

  if not found then
    return query select p_worker_id, p_local_date, 'unknown_planning'::text,
      'assignment'::text, v_assignment.id, v_assignment.calendar_id, null::text,
      null::smallint, null::boolean, null::time, null::time, false,
      'La asignación no tiene un calendario vigente.'::text;
    return;
  end if;

  select count(*) into v_exception_count
    from public.labor_calendar_exceptions e
   where e.worker_id = p_worker_id
     and e.local_date = p_local_date
     and e.status = 'active'
     and (e.calendar_id is null or e.calendar_id = v_calendar.id);

  if v_exception_count > 0 then
    return query
    select p_worker_id, p_local_date,
      case when v_exception_count > 1 then 'multiple_segments' else
        case e.exception_type when 'holiday' then 'holiday' when 'rest' then 'rest' else 'exception' end
      end,
      'exception'::text, v_assignment.id, v_calendar.id, v_calendar.timezone,
      e.sequence_no,
      e.exception_type in ('working','shift_override'), e.start_local, e.end_local,
      e.ends_next_day, e.reason
      from public.labor_calendar_exceptions e
     where e.worker_id = p_worker_id
       and e.local_date = p_local_date
       and e.status = 'active'
       and (e.calendar_id is null or e.calendar_id = v_calendar.id)
     order by e.sequence_no;
    return;
  end if;

  select count(*) into v_rule_count
    from public.labor_calendar_rules r
   where r.calendar_id = v_calendar.id
     and r.weekday = extract(isodow from p_local_date)::smallint;

  if v_rule_count = 0 then
    return query select p_worker_id, p_local_date, 'unknown_planning'::text,
      'calendar'::text, v_assignment.id, v_calendar.id, v_calendar.timezone,
      null::smallint, null::boolean, null::time, null::time, false,
      'No existe una regla semanal para la fecha.'::text;
    return;
  end if;

  return query
  select p_worker_id, p_local_date,
    case when v_rule_count > 1 then 'multiple_segments' else 'planned' end,
    'calendar_rule'::text, v_assignment.id, v_calendar.id, v_calendar.timezone,
    r.sequence_no, r.is_working_day, r.start_local, r.end_local,
    r.ends_next_day,
    case when r.ends_next_day then 'Turno planificado con cruce de medianoche.'
         else 'Regla semanal vigente.' end
    from public.labor_calendar_rules r
   where r.calendar_id = v_calendar.id
     and r.weekday = extract(isodow from p_local_date)::smallint
   order by r.sequence_no;
end;
$$;

revoke all on function public.get_effective_labor_calendar(uuid, date) from public, anon;
grant execute on function public.get_effective_labor_calendar(uuid, date) to authenticated;

-- Qualify the outer row in the existing employee read policies. Without the
-- qualification PostgreSQL binds id/calendar_id to the subquery alias and an
-- employee's own assigned calendar is silently filtered out.
drop policy if exists labor_calendars_read on public.labor_calendars;
create policy labor_calendars_read on public.labor_calendars for select to authenticated using (
  public.can_manage_labor_calendar(organization_id)
  or exists (
    select 1 from public.labor_calendar_assignments a
     where a.calendar_id = labor_calendars.id
       and public.is_active_worker_owner(a.worker_id)
  )
);

drop policy if exists labor_calendar_rules_read on public.labor_calendar_rules;
create policy labor_calendar_rules_read on public.labor_calendar_rules for select to authenticated using (
  public.can_manage_labor_calendar(organization_id)
  or exists (
    select 1 from public.labor_calendar_assignments a
     where a.calendar_id = labor_calendar_rules.calendar_id
       and public.is_active_worker_owner(a.worker_id)
  )
);
