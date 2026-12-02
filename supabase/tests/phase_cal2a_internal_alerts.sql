-- CAL-2A: alertas internas idempotentes, explicables y sin efectos sobre fichajes.
begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;

set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);

insert into public.labor_calendars
  (id, organization_id, name, timezone, territorial_scope, valid_from, created_by, updated_by)
values
  ('ca200000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'CAL-2A alert fixture', 'Europe/Madrid', 'company', '2026-01-01', auth.uid(), auth.uid());
insert into public.labor_calendar_rules
  (calendar_id, organization_id, weekday, sequence_no, is_working_day, start_local, end_local, created_by, updated_by)
select 'ca200000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', d, 1, true,
       '09:00'::time, '17:00'::time, auth.uid(), auth.uid()
from generate_series(1,5) d;
insert into public.labor_calendar_rules
  (calendar_id, organization_id, weekday, sequence_no, is_working_day, start_local, end_local, created_by, updated_by)
values ('ca200000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 2, 2, true,
        '18:00','20:00',auth.uid(),auth.uid());
insert into public.labor_calendar_assignments
  (id, organization_id, worker_id, calendar_id, valid_from, created_by, updated_by)
values ('ca200000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'ca200000-0000-0000-0000-000000000001',
        '2026-01-01', auth.uid(), auth.uid());

select pg_temp.assert_true((select count(*) = 1 from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-05') where result_status='no_punch'), 'one scheduled day');
select pg_temp.assert_true((select count(*) = 2 from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-06') where result_status='no_punch'), 'two scheduled days');
select pg_temp.assert_true((select count(*) = 3 from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-07') where result_status='no_punch'), 'three scheduled days');
select pg_temp.assert_true((select count(*) = 4 from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-08') where result_status='no_punch'), 'four scheduled days');

-- A rest exception is not an unjustified absence and does not create a work session.
insert into public.labor_calendar_exceptions
  (organization_id, worker_id, calendar_id, local_date, exception_type, reason, created_by, updated_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
        'ca200000-0000-0000-0000-000000000001','2026-01-09','rest','Descanso ficticio',auth.uid(),auth.uid());
select pg_temp.assert_true((select result_status='rest' and attendance_status='no_punch'
  from public.detect_labor_calendar_exceptions('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-09','2026-01-09')), 'rest is explicit');
select pg_temp.assert_true((select count(*)=0 from public.work_sessions where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'
  and clock_in_at::date between '2026-01-05' and '2026-01-08'), 'detector never writes sessions');

insert into public.labor_calendar_exceptions
  (organization_id, worker_id, calendar_id, local_date, exception_type, reason, created_by, updated_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
        'ca200000-0000-0000-0000-000000000001','2026-01-12','holiday','Festivo ficticio',auth.uid(),auth.uid());
select pg_temp.assert_true((select result_status='holiday' from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-12','2026-01-12')), 'holiday is explicit');

insert into public.absence_types(organization_id, code, name, created_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','cal2a-pending','CAL-2A pendiente',auth.uid());
select public.create_absence_request('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
  (select id from public.absence_types where code='cal2a-pending'), '2026-01-08','2026-01-08','Europe/Madrid','Pendiente ficticia');
select pg_temp.assert_true((select result_status='pending_request' from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-08','2026-01-08')), 'pending request is not approved absence');
select public.resolve_absence_request((select id from public.absence_requests where reason='Pendiente ficticia' order by created_at desc limit 1),1,'approved','Aprobada ficticia');
select pg_temp.assert_true((select result_status='approved_absence' from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-08','2026-01-08')), 'approved absence excluded');

select pg_temp.assert_true((select result_status='planned' and attendance_status='not_started' from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
  current_date + ((8 - extract(isodow from current_date)::integer + 7) % 7) + 7,
  current_date + ((8 - extract(isodow from current_date)::integer + 7) % 7) + 7)), 'future day not alerted');
insert into public.labor_calendar_exceptions
  (organization_id, worker_id, calendar_id, local_date, exception_type, sequence_no, start_local, end_local, reason, created_by, updated_by)
values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','ca200000-0000-0000-0000-000000000001','2026-01-13','shift_override',1,'08:00','12:00','Turno partido 1',auth.uid(),auth.uid()),
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','ca200000-0000-0000-0000-000000000001','2026-01-13','shift_override',2,'13:00','17:00','Turno partido 2',auth.uid(),auth.uid());
select pg_temp.assert_true((select count(*)=2 from public.get_effective_labor_calendar(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-13')), 'split shift resolved');
select pg_temp.assert_true((select timezone='Europe/Madrid' from public.get_effective_labor_calendar(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-03-30') limit 1), 'IANA DST timezone retained');
select pg_temp.assert_true((select result_status='unknown_planning' from public.detect_labor_calendar_exceptions(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-10','2026-01-10')), 'unknown planning is not alerted');

select pg_temp.assert_true((select count(*)=1 from public.evaluate_labor_alerts(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-07')), 'three-day alert detected');
select pg_temp.assert_true((select status='pending_review' from public.labor_alerts
  where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and alert_type='scheduled_without_punch'), 'alert pending review');
select pg_temp.assert_true((select cardinality(evidence_dates)=3 from public.labor_alerts
  where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and alert_type='scheduled_without_punch'), 'alert stores three evidence dates');
select pg_temp.assert_true((select count(*)=1 from public.labor_alert_audit_log l join public.labor_alerts a on a.id=l.alert_id
  where a.worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and l.action='detected'), 'detection audited once');
select pg_temp.assert_true((select count(*)=1 from public.evaluate_labor_alerts(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-07')), 'repeat evaluation idempotent');
select pg_temp.assert_true((select count(*)=1 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'
  and alert_type='scheduled_without_punch'), 'no duplicate alert');
select pg_temp.assert_true((select count(*)=1 from public.labor_alert_audit_log l join public.labor_alerts a on a.id=l.alert_id
  where a.worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and l.action='detected'), 'no duplicate audit');
select public.create_absence_request('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
  (select id from public.absence_types where code='cal2a-pending'), '2026-01-05','2026-01-05','Europe/Madrid','Corrección de evidencia');
select public.resolve_absence_request((select id from public.absence_requests where reason='Corrección de evidencia' order by created_at desc limit 1),1,'approved','Corrección aprobada');
select public.evaluate_labor_alerts('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-07');
select pg_temp.assert_true((select status='superseded' from public.labor_alerts
  where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and alert_type='scheduled_without_punch'), 'reevaluation supersedes stale alert');
select pg_temp.assert_true((select count(*)=2 from public.labor_alert_audit_log l join public.labor_alerts a on a.id=l.alert_id
  where a.worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'), 'reevaluation is audited');
select pg_temp.assert_true((select not exists(select 1 from public.labor_alerts where organization_id='bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb')), 'no foreign alerts');
select pg_temp.assert_true((select not has_table_privilege('authenticated','public.labor_alerts','INSERT,UPDATE,DELETE')), 'direct alert writes denied');
select pg_temp.assert_true((select not has_table_privilege('anon','public.labor_alerts','SELECT')), 'anon alert read denied');

do $$ begin
  set local role authenticated;
  perform set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
  begin perform public.evaluate_labor_alerts('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-07');
    raise exception 'admin without labor capability evaluated alert';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claim.sub','44444444-4444-4444-4444-444444444444',true);
  begin perform public.evaluate_labor_alerts('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-07');
    raise exception 'foreign organization evaluated alert';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
  begin perform public.evaluate_labor_alerts('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-08');
    raise exception 'employee evaluated administrative alert';
  exception when insufficient_privilege then null; end;
end $$;
select 'phase_cal2a_internal_alerts: OK' as result;
rollback;
