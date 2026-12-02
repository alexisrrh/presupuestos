\set ON_ERROR_STOP on
begin;
create function pg_temp.assert_true(p_ok boolean,p_message text) returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %',p_message; end if; end; $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select set_config('request.jwt.claim.role','authenticated',true);
insert into public.absence_types(organization_id,code,name,created_by) values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','e2e-neutral','Ausencia ficticia E2E',auth.uid());
select pg_temp.assert_true((public.create_absence_request('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',(select id from public.absence_types where code='e2e-neutral'),'2027-02-01','2027-02-02','Europe/Madrid','Motivo ficticio')).status='pending','owner creates pending request');
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true((select count(*) from public.absence_requests where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and status='pending')=1,'employee reads own request');
do $$ begin begin perform public.resolve_absence_request((select id from public.absence_requests limit 1),1,'approved','no'); raise exception 'FALLO employee resolves'; exception when insufficient_privilege then null; end; end $$;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select pg_temp.assert_true((public.resolve_absence_request((select id from public.absence_requests limit 1),1,'approved','Revisado')).status='approved','owner resolves request');
select pg_temp.assert_true((select count(*) from public.absence_request_audit_log where request_id=(select id from public.absence_requests limit 1))=2,'request audit append only');
rollback;
select 'phase_cal1d_absence_requests: OK' as result;
