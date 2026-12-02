-- CAL-2C: evaluación interna por organización.
-- La función es invocable bajo demanda por un proceso interno autorizado;
-- no crea cron, scheduler ni canales de comunicación.

create or replace function public.evaluate_labor_alerts_for_organization(
  p_organization_id uuid,
  p_start_date date,
  p_end_date date
)
returns table (
  worker_id uuid,
  alert_id uuid,
  status text,
  source_fingerprint text
)
language plpgsql
security definer
set search_path = public, auth, pg_catalog
as $$
declare
  v_worker public.workers;
  v_alert record;
begin
  if p_organization_id is null or p_start_date is null or p_end_date is null
     or p_end_date < p_start_date then
    raise exception 'Organización e intervalo son obligatorios y válidos'
      using errcode = '22023';
  end if;

  if not public.can_manage_labor_calendar(p_organization_id) then
    raise insufficient_privilege;
  end if;

  -- Serializa la misma ventana de organización para que dos ejecuciones
  -- concurrentes deleguen la idempotencia por trabajador al motor CAL-2A.
  perform pg_advisory_xact_lock(hashtextextended(
    'cal2c:' || p_organization_id::text || ':' || p_start_date::text || ':' || p_end_date::text,
    0));

  for v_worker in
    select w.*
      from public.workers w
     where w.organization_id = p_organization_id
       and w.status <> 'archived'
     order by w.id
  loop
    for v_alert in
      select a.id, a.status, a.source_fingerprint
        from public.evaluate_labor_alerts(v_worker.id, p_start_date, p_end_date) a
    loop
      worker_id := v_worker.id;
      alert_id := v_alert.id;
      status := v_alert.status;
      source_fingerprint := v_alert.source_fingerprint;
      return next;
    end loop;
  end loop;
end;
$$;

alter function public.evaluate_labor_alerts_for_organization(uuid, date, date) owner to postgres;
revoke all on function public.evaluate_labor_alerts_for_organization(uuid, date, date) from public, anon;
grant execute on function public.evaluate_labor_alerts_for_organization(uuid, date, date) to authenticated;
