-- CAL-2B: bandeja segura y revisión con control de revisión.
begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select gen_random_uuid() as calendar_id \gset

insert into public.labor_calendars(id, organization_id, name, timezone, territorial_scope, valid_from, created_by, updated_by)
values (:'calendar_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','CAL-2B fixture','Europe/Madrid','company','2026-01-01',auth.uid(),auth.uid());
insert into public.labor_calendar_rules(calendar_id, organization_id, weekday, sequence_no, is_working_day, start_local, end_local, created_by, updated_by)
select :'calendar_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',d,1,true,'09:00','17:00',auth.uid(),auth.uid() from generate_series(1,3) d;
insert into public.labor_calendar_assignments(organization_id,worker_id,calendar_id,valid_from,created_by,updated_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',:'calendar_id','2026-01-01',auth.uid(),auth.uid());
select public.evaluate_labor_alerts('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','2026-01-05','2026-01-07');

select pg_temp.assert_true((select count(*)=1 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'authorized owner lists alert');
select pg_temp.assert_true((select status='pending_review' and revision=1 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'new alert pending');
select pg_temp.assert_true((select has_function_privilege('authenticated','public.review_labor_alert(uuid,integer,text,text)','EXECUTE')), 'authenticated can execute review RPC');
select pg_temp.assert_true((select not has_function_privilege('anon','public.review_labor_alert(uuid,integer,text,text)','EXECUTE')), 'anon cannot execute review RPC');

select public.review_labor_alert((select id from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),1,'resolved','Revisada con datos ficticios');
select pg_temp.assert_true((select status='resolved' and reviewed_by=auth.uid() and revision=2 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'owner resolves and audit fields persist');
select pg_temp.assert_true((select count(*)=2 from public.labor_alert_audit_log where alert_id=(select id from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1')), 'detection and resolution history retained');

do $$ begin
  begin perform public.review_labor_alert((select id from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),1,'dismissed','Intento obsoleto');
    raise exception 'stale review accepted';
  exception when sqlstate '40001' then null; end;
end $$;
select pg_temp.assert_true((select status='resolved' and revision=2 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'stale review does not overwrite');
select pg_temp.assert_true((select not has_table_privilege('authenticated','public.labor_alerts','UPDATE')), 'direct alert update denied');

select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true((select count(*)=0 from public.labor_alerts), 'employee cannot read administrative alerts');
select 'phase_cal2b_alert_review: OK' as result;
rollback;
