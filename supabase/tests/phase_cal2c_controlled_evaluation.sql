-- CAL-2C: ejecución interna bajo demanda, idempotente y sin reapertura silenciosa.
begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select gen_random_uuid() as calendar_id \gset

insert into public.labor_calendars(id, organization_id, name, timezone, territorial_scope, valid_from, created_by, updated_by)
values (:'calendar_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','CAL-2C fixture','Europe/Madrid','company','2026-02-01',auth.uid(),auth.uid());
insert into public.labor_calendar_rules(calendar_id, organization_id, weekday, sequence_no, is_working_day, start_local, end_local, created_by, updated_by)
select :'calendar_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',d,1,true,'09:00','17:00',auth.uid(),auth.uid() from generate_series(1,3) d;
insert into public.labor_calendar_assignments(organization_id,worker_id,calendar_id,valid_from,created_by,updated_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',:'calendar_id','2026-02-01',auth.uid(),auth.uid());

select * from public.evaluate_labor_alerts_for_organization('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','2026-02-02','2026-02-04');
select pg_temp.assert_true((select count(*) = 1 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'batch detects one alert');
select pg_temp.assert_true((select has_function_privilege('authenticated','public.evaluate_labor_alerts_for_organization(uuid,date,date)','EXECUTE')), 'authenticated can invoke controlled batch');
select pg_temp.assert_true((select not has_function_privilege('anon','public.evaluate_labor_alerts_for_organization(uuid,date,date)','EXECUTE')), 'anon cannot invoke controlled batch');

select public.review_labor_alert((select id from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),1,'resolved','Revisión CAL-2C ficticia');
select * from public.evaluate_labor_alerts_for_organization('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','2026-02-02','2026-02-04');
select pg_temp.assert_true((select count(*) = 1 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'repeated evaluation does not duplicate');
select pg_temp.assert_true((select status='resolved' and revision=2 from public.labor_alerts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'repeated evaluation does not reopen reviewed alert');
select pg_temp.assert_true((select count(*)=2 from public.labor_alert_audit_log where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'), 'audit keeps detection and review');

select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
do $$ begin
  begin perform public.evaluate_labor_alerts_for_organization('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','2026-02-02','2026-02-04');
    raise exception 'employee batch accepted';
  exception when insufficient_privilege then null; end;
end $$;
select 'phase_cal2c_controlled_evaluation: OK' as result;
rollback;
