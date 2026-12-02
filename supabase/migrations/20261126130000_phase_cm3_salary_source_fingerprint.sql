-- CM-3: los cambios salariales también invalidan un borrador revisado.
-- No modifica fichajes ni permite escrituras directas desde la aplicación.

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
        and coalesce(s.clock_out_at, s.clock_in_at) >= p_period_start::timestamp at time zone 'Europe/Madrid'), '[]')
    || coalesce((select jsonb_agg(to_jsonb(r) order by r.id)::text
      from public.work_session_correction_requests r
      where r.worker_id = p_worker_id
        and r.created_at < (p_period_end + 1)::timestamp at time zone 'Europe/Madrid'), '[]')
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
