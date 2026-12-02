begin;
delete from public.labor_alert_audit_log where alert_id in (select id from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2');
delete from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2';
delete from public.labor_calendar_assignments where id='cb200000-0000-0000-0000-000000000001';
delete from public.labor_calendar_rules where calendar_id='cb200000-0000-0000-0000-000000000001';
delete from public.labor_calendars where id='cb200000-0000-0000-0000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
insert into public.labor_calendars(id, organization_id, name, timezone, territorial_scope, valid_from, created_by, updated_by)
values ('cb200000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','CAL-2B E2E','Europe/Madrid','company','2026-01-01',auth.uid(),auth.uid());
insert into public.labor_calendar_rules(calendar_id, organization_id, weekday, sequence_no, is_working_day, start_local, end_local, created_by, updated_by)
select 'cb200000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',d,1,true,'09:00','17:00',auth.uid(),auth.uid() from generate_series(1,3) d;
insert into public.labor_calendar_assignments(id,organization_id,worker_id,calendar_id,valid_from,created_by,updated_by)
values ('cb200000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','cb200000-0000-0000-0000-000000000001','2026-01-01',auth.uid(),auth.uid());
select public.evaluate_labor_alerts('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2026-01-05','2026-01-07');
commit;
