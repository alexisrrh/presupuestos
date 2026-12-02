-- CAL-2A: detección manual de tres jornadas programadas sin fichaje.
-- No crea jornadas, descuentos, sanciones, correo ni tareas programadas.

create table if not exists public.labor_alerts (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  alert_type text not null check (alert_type in ('scheduled_without_punch')),
  period_start date not null,
  period_end date not null,
  evidence_dates date[] not null check (cardinality(evidence_dates) >= 3),
  evidence jsonb not null default '{}'::jsonb,
  source_fingerprint text not null,
  status text not null default 'pending_review'
    check (status in ('candidate','pending_review','acknowledged','resolved','dismissed','superseded')),
  detected_at timestamptz not null default now(),
  detected_by uuid references auth.users(id) on delete set null,
  supersedes_alert_id uuid references public.labor_alerts(id) on delete restrict,
  revision integer not null default 1 check (revision > 0),
  unique (worker_id, alert_type, source_fingerprint),
  check (period_end >= period_start),
  check (cardinality(evidence_dates) >= 3)
);

create table if not exists public.labor_alert_audit_log (
  id bigint generated always as identity primary key,
  alert_id uuid not null references public.labor_alerts(id) on delete restrict,
  organization_id uuid not null references public.organizations(id) on delete restrict,
  worker_id uuid not null references public.workers(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null check (action in ('detected','superseded','acknowledged','resolved','dismissed')),
  details jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now()
);

create index if not exists labor_alerts_org_status_idx
  on public.labor_alerts(organization_id, status, detected_at desc);
create index if not exists labor_alerts_worker_period_idx
  on public.labor_alerts(worker_id, period_start, period_end);
create index if not exists labor_alert_audit_alert_idx
  on public.labor_alert_audit_log(alert_id, occurred_at);

alter table public.labor_alerts enable row level security;
alter table public.labor_alert_audit_log enable row level security;

drop policy if exists labor_alerts_admin_read on public.labor_alerts;
create policy labor_alerts_admin_read on public.labor_alerts
  for select to authenticated
  using (public.can_manage_labor_calendar(organization_id));

drop policy if exists labor_alert_audit_admin_read on public.labor_alert_audit_log;
create policy labor_alert_audit_admin_read on public.labor_alert_audit_log
  for select to authenticated
  using (public.can_manage_labor_calendar(organization_id));

revoke all on public.labor_alerts, public.labor_alert_audit_log from public, anon, authenticated;
grant select on public.labor_alerts, public.labor_alert_audit_log to authenticated;

create or replace function public.evaluate_labor_alerts(
  p_worker_id uuid,
  p_start_date date,
  p_end_date date
)
returns table (
  id uuid,
  organization_id uuid,
  worker_id uuid,
  alert_type text,
  period_start date,
  period_end date,
  evidence_dates date[],
  evidence jsonb,
  source_fingerprint text,
  status text,
  detected_at timestamptz,
  detected_by uuid,
  supersedes_alert_id uuid,
  revision integer
)
language plpgsql
security definer
set search_path = public, auth, pg_catalog
as $$
declare
  v_org uuid;
  v_row record;
  v_dates date[] := '{}'::date[];
  v_start date;
  v_end date;
  v_fingerprint text;
  v_existing public.labor_alerts;
  v_previous public.labor_alerts;
  v_alert public.labor_alerts;
  v_has_previous boolean;
begin
  if p_worker_id is null or p_start_date is null or p_end_date is null or p_end_date < p_start_date then
    raise exception 'Trabajador e intervalo son obligatorios y válidos' using errcode = '22023';
  end if;

  select w.organization_id into v_org
    from public.workers w
   where w.id = p_worker_id and w.status <> 'archived';
  if v_org is null or not public.can_manage_labor_calendar(v_org) then
    raise insufficient_privilege;
  end if;

  -- Serialize evaluations for one worker/interval so idempotency and supersession
  -- cannot produce duplicate alerts or duplicate audit events.
  perform pg_advisory_xact_lock(hashtextextended(
    p_worker_id::text || ':' || p_start_date::text || ':' || p_end_date::text, 0));

  for v_row in
    select * from public.detect_labor_calendar_exceptions(p_worker_id, p_start_date, p_end_date)
    order by local_date
  loop
    if v_row.result_status = 'no_punch' then
      v_dates := array_append(v_dates, v_row.local_date);
      if cardinality(v_dates) = 3 then
        v_start := v_dates[1];
        v_end := v_dates[3];
        v_fingerprint := md5(
          p_worker_id::text || '|' || v_start::text || '|' || v_end::text || '|' || array_to_string(v_dates, ','));

        select * into v_existing
          from public.labor_alerts a
         where a.worker_id = p_worker_id
           and a.alert_type = 'scheduled_without_punch'
           and a.source_fingerprint = v_fingerprint;
        if found then
          return query select v_existing.id, v_existing.organization_id, v_existing.worker_id,
            v_existing.alert_type, v_existing.period_start, v_existing.period_end,
            v_existing.evidence_dates, v_existing.evidence, v_existing.source_fingerprint,
            v_existing.status, v_existing.detected_at, v_existing.detected_by,
            v_existing.supersedes_alert_id, v_existing.revision;
          return;
        end if;

        select * into v_previous
          from public.labor_alerts a
         where a.worker_id = p_worker_id
           and a.alert_type = 'scheduled_without_punch'
           and a.period_start = v_start
           and a.period_end = v_end
           and a.status <> 'superseded'
         order by a.detected_at desc
         limit 1;

        v_has_previous := found;
        if v_has_previous then
          update public.labor_alerts a
             set status = 'superseded', revision = a.revision + 1
           where a.id = v_previous.id;
        end if;

        insert into public.labor_alerts (
          organization_id, worker_id, alert_type, period_start, period_end,
          evidence_dates, evidence, source_fingerprint, status, detected_by,
          supersedes_alert_id
        ) values (
          v_org, p_worker_id, 'scheduled_without_punch', v_start, v_end,
          v_dates,
          jsonb_build_object(
            'rule', 'three_scheduled_workdays_without_punch',
            'days', to_jsonb(v_dates),
            'evaluated_start', p_start_date,
            'evaluated_end', p_end_date
          ),
          v_fingerprint, 'pending_review', auth.uid(),
          case when v_has_previous then v_previous.id else null end
        ) returning * into v_alert;

        if v_has_previous then
          insert into public.labor_alert_audit_log(alert_id, organization_id, worker_id, actor_id, action, details)
          values (v_previous.id, v_org, p_worker_id, auth.uid(), 'superseded',
            jsonb_build_object('replacement_fingerprint', v_fingerprint));
        end if;
        insert into public.labor_alert_audit_log(alert_id, organization_id, worker_id, actor_id, action, details)
        values (v_alert.id, v_org, p_worker_id, auth.uid(), 'detected', v_alert.evidence);

        return query select v_alert.id, v_alert.organization_id, v_alert.worker_id,
          v_alert.alert_type, v_alert.period_start, v_alert.period_end,
          v_alert.evidence_dates, v_alert.evidence, v_alert.source_fingerprint,
          v_alert.status, v_alert.detected_at, v_alert.detected_by,
          v_alert.supersedes_alert_id, v_alert.revision;
        return;
      end if;
    elsif v_row.result_status not in ('rest', 'holiday') then
      v_dates := '{}'::date[];
    end if;
  end loop;

  -- A later approved absence/correction can remove the qualifying sequence.
  -- Keep the original record and append a supersession event instead of
  -- silently leaving a pending alert active.
  for v_previous in
    select * from public.labor_alerts a
     where a.worker_id = p_worker_id
       and a.alert_type = 'scheduled_without_punch'
       and a.status <> 'superseded'
       and a.period_start <= p_end_date
       and a.period_end >= p_start_date
  loop
    update public.labor_alerts a
       set status = 'superseded', revision = a.revision + 1
     where a.id = v_previous.id;
    insert into public.labor_alert_audit_log(alert_id, organization_id, worker_id, actor_id, action, details)
    values (v_previous.id, v_org, p_worker_id, auth.uid(), 'superseded',
      jsonb_build_object('reason', 'qualifying_sequence_no_longer_present',
                         'evaluated_start', p_start_date,
                         'evaluated_end', p_end_date));
  end loop;
end;
$$;

alter function public.evaluate_labor_alerts(uuid, date, date) owner to postgres;
revoke all on function public.evaluate_labor_alerts(uuid, date, date) from public, anon;
grant execute on function public.evaluate_labor_alerts(uuid, date, date) to authenticated;
