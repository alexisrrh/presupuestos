-- CAL-1E: detección explicable, sin mutar fichajes ni convertir huecos en sanciones.
begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;

set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);

insert into public.labor_calendars
  (id, organization_id, name, timezone, territorial_scope, valid_from, created_by, updated_by)
values
  ('ce100000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'CAL-1E fixture', 'Europe/Madrid', 'company', '2026-01-01',
   auth.uid(), auth.uid());
insert into public.labor_calendar_rules
  (calendar_id, organization_id, weekday, sequence_no, is_working_day,
   start_local, end_local, created_by, updated_by)
values
  ('ce100000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   1, 1, true, '09:00', '13:00', auth.uid(), auth.uid()),
  ('ce100000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   1, 2, true, '14:00', '18:00', auth.uid(), auth.uid());
insert into public.labor_calendar_assignments
  (id, organization_id, worker_id, calendar_id, valid_from, created_by, updated_by)
values
  ('ce100000-0000-0000-0000-000000000011', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'ce100000-0000-0000-0000-000000000001',
   '2026-01-01', auth.uid(), auth.uid());

select pg_temp.assert_true(
  (select result_status = 'planned' and attendance_status = 'not_started'
     from public.detect_labor_calendar_exceptions(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
       current_date + ((8 - extract(isodow from current_date)::integer + 7) % 7) + 7,
       current_date + ((8 - extract(isodow from current_date)::integer + 7) % 7) + 7)),
  'future planned day is not reported as a missing punch');

select pg_temp.assert_true(
  (select result_status = 'no_punch'
     from public.detect_labor_calendar_exceptions(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-05')),
  'planned split-shift day without punch is no_punch');

select pg_temp.assert_true(
  (select result_status = 'unknown_planning'
     from public.detect_labor_calendar_exceptions(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-07','2026-01-07')),
  'missing planning is unknown, not unjustified absence');

select pg_temp.assert_true(
  (select result_status = 'unknown_planning'
     from public.detect_labor_calendar_exceptions(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-08','2026-01-08')),
  'unknown planning is explicit');

insert into public.absence_types(organization_id, code, name, created_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','cal1e-pending','Solicitud CAL-1E',auth.uid());
select public.create_absence_request(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
  (select id from public.absence_types where code='cal1e-pending'),
  '2026-01-05','2026-01-05','Europe/Madrid','Pendiente ficticia CAL-1E');

select pg_temp.assert_true(
  (select result_status = 'pending_request'
     from public.detect_labor_calendar_exceptions(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-05')),
  'pending request does not alter hours');

select pg_temp.assert_true(
  (select count(*) = 0 from public.work_sessions
    where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'
      and clock_in_at::date='2026-01-07'),
  'detection does not create work sessions');

do $$ begin
  begin
    perform public.detect_labor_calendar_exceptions(
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1','2027-01-04','2027-01-04');
    raise exception 'employee read of foreign worker was accepted';
  exception when insufficient_privilege then null;
  end;
end $$;

rollback;
select 'phase_cal1e_controlled_detection: OK' as result;

\n