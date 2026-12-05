-- Preparación interna: solo lectura. No genera incidencias ni envía correo.
create function public.get_time_clock_reminder_preview(p_organization_id uuid, p_from date, p_to date)
returns table (
  worker_id uuid, first_name text, last_name text, email text, email_status text,
  access_enabled boolean, missing_dates date[], incomplete_dates date[], unknown_days integer
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null or p_organization_id is null or not public.can_manage_labor_calendar(p_organization_id) then
    raise exception using errcode='42501', message='No tienes permiso para preparar recordatorios de esta organización.';
  end if;
  if p_from is null or p_to is null or p_from > p_to or p_to-p_from > 30 or p_to >= (now() at time zone 'Europe/Madrid')::date then
    raise exception using errcode='22023', message='Selecciona hasta 31 días ya terminados.';
  end if;

  return query
    with roster as materialized (
      select w.id,w.first_name,w.last_name,w.user_id,w.start_date,nullif(btrim(w.email),'') as contact_email,
        count(*) over (partition by nullif(lower(btrim(w.email)),'')) as same_email_count
      from public.workers w
      where w.organization_id=p_organization_id and w.status='active'
    )
    select w.id,w.first_name,w.last_name,
      case when contact.status='valid' then w.contact_email end,
      contact.status,exists(select 1 from public.organization_members m where m.organization_id=p_organization_id and m.user_id=w.user_id and m.is_active),
      coalesce(summary.missing,'{}'::date[]),coalesce(summary.incomplete,'{}'::date[]),coalesce(summary.unknowns,0)
    from roster w
    cross join lateral (
      select case when w.contact_email is null then 'missing'
        when w.contact_email !~ '^[A-Za-z0-9._+%-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$' then 'invalid'
        when w.same_email_count>1 then 'shared' else 'valid' end as status
    ) contact
    cross join lateral (
      select
        array_agg(d.local_date order by d.local_date) filter(where d.result_status='no_punch' and d.planning_status in ('planned','multiple_segments') and d.pending_request_count=0 and d.approved_absence_count=0 and not pending.has_pending) as missing,
        array_agg(d.local_date order by d.local_date) filter(where d.result_status='incomplete' and d.pending_request_count=0 and d.approved_absence_count=0 and d.planning_status in ('planned','multiple_segments') and not pending.has_pending) as incomplete,
        count(*) filter(where d.planning_status='unknown_planning')::integer as unknowns
      from public.detect_labor_calendar_exceptions(w.id,least(p_to,greatest(p_from,coalesce(w.start_date,p_from))),p_to) d
      cross join lateral (
        select exists (
          select 1 from public.work_session_correction_requests c
          left join public.work_sessions s on s.id=c.work_session_id and s.worker_id=w.id
          where c.worker_id=w.id and c.organization_id=p_organization_id and c.status='pending'
            and (d.local_date=(c.proposed_clock_in_at at time zone coalesce(d.timezone,'Europe/Madrid'))::date
              or d.local_date=(s.clock_in_at at time zone coalesce(d.timezone,'Europe/Madrid'))::date)
        ) as has_pending
      ) pending
      where d.local_date>=coalesce(w.start_date,p_from) and extract(isodow from d.local_date)<=5
    ) summary
    where w.start_date is null or w.start_date<=p_to
    order by w.last_name,w.first_name,w.id;
end;
$$;
revoke all on function public.get_time_clock_reminder_preview(uuid,date,date) from public, anon;
grant execute on function public.get_time_clock_reminder_preview(uuid,date,date) to authenticated;
