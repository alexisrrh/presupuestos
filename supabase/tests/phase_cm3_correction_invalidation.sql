\set ON_ERROR_STOP on
begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if;
end;
$$;

-- Fixture dedicada: worker2, septiembre de 2027. Todo se revierte al final.
reset role;
delete from public.monthly_control_audit_log where draft_id in (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-09-01');
delete from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-09-01';
delete from public.worker_salary_reference_audit_log where salary_reference_id='cccccccc-cccc-cccc-cccc-cccccccccc41';
delete from public.worker_salary_references where id='cccccccc-cccc-cccc-cccc-cccccccccc41';
delete from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and valid_from='2027-09-01';
delete from public.work_session_correction_request_audit_log where request_id in ('cccccccc-cccc-cccc-cccc-cccccccccc41','cccccccc-cccc-cccc-cccc-cccccccccc42');
delete from public.work_session_correction_requests where id in ('cccccccc-cccc-cccc-cccc-cccccccccc41','cccccccc-cccc-cccc-cccc-cccccccccc42');
delete from public.work_session_audit_log where work_session_id='cccccccc-cccc-cccc-cccc-cccccccccc41';
delete from public.work_sessions where id='cccccccc-cccc-cccc-cccc-cccccccccc41';

insert into public.worker_employment_records
 (worker_id,organization_id,contract_type,contractual_hours,hire_date,valid_from,valid_to,version,change_reason,created_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','indefinido',40,'2027-01-01','2027-09-01','2027-12-31',30,'Fixture corrección CM-3','11111111-1111-1111-1111-111111111111');
insert into public.worker_salary_references
 (id,organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
values ('cccccccc-cccc-cccc-cccc-cccccccccc41','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','monthly',1800,'2027-09-01','2027-09-30',30,'Referencia corrección CM-3','11111111-1111-1111-1111-111111111111');
insert into public.work_sessions
 (id,organization_id,worker_id,clock_in_at,clock_out_at,status,clock_in_actor_id,clock_out_actor_id)
values ('cccccccc-cccc-cccc-cccc-cccccccccc41','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2027-09-10 08:00:00+02','2027-09-10 16:00:00+02','closed','33333333-3333-3333-3333-333333333333','33333333-3333-3333-3333-333333333333');

-- Primera corrección aprobada por el owner mediante el RPC 2F.
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select (public.submit_work_session_correction_request('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','cccccccc-cccc-cccc-cccc-cccccccccc41','time_correction','2027-09-10 08:00:00+02','2027-09-10 16:15:00+02','Primera corrección aprobada'));
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select (public.resolve_work_session_correction_request((select id from public.work_session_correction_requests where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and status='pending' limit 1),1,'approved','Aprobación inicial CM-3'));
select pg_temp.assert_true((select clock_out_at='2027-09-10 16:15:00+02' and revision=2 from public.work_sessions where id='cccccccc-cccc-cccc-cccc-cccccccccc41'),'first approved correction changed effective session');

select public.prepare_monthly_control('2027-09-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'::uuid);
select (public.submit_monthly_control_for_review((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-09-01'),1,'Enviar corrección CM-3'));
select (public.review_monthly_control((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-09-01'),2,'Revisar corrección CM-3'));
create temporary table cm3_before as
 select id, revision, status, source_fingerprint, (select count(*) from public.monthly_control_audit_log where draft_id=d.id) audit_count
 from public.monthly_control_drafts d
 where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-09-01';

-- Segunda rectificación autorizada: no se muta la corrección histórica; se crea otro evento 2F.
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select (public.submit_work_session_correction_request('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','cccccccc-cccc-cccc-cccc-cccccccccc41','time_correction','2027-09-10 08:00:00+02','2027-09-10 16:30:00+02','Rectificación posterior autorizada'));
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select (public.resolve_work_session_correction_request((select id from public.work_session_correction_requests where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and status='pending' limit 1),1,'approved','Rectificación posterior aprobada'));

select pg_temp.assert_true((select clock_out_at='2027-09-10 16:30:00+02' and revision=3 from public.work_sessions where id='cccccccc-cccc-cccc-cccc-cccccccccc41'),'second approved correction changed effective session');
select public.prepare_monthly_control('2027-09-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'::uuid);
select pg_temp.assert_true((select status='needs_review' and revision=(select revision+1 from cm3_before) from public.monthly_control_drafts where id=(select id from cm3_before)),'approved correction invalidates reviewed draft');
select pg_temp.assert_true((select d.source_fingerprint <> cm3_before.source_fingerprint from public.monthly_control_drafts d, cm3_before where d.id=cm3_before.id),'fingerprint changed after correction');
select pg_temp.assert_true((select count(*)=1 from public.monthly_control_audit_log where draft_id=(select id from cm3_before) and action='stale_detected'),'stale correction audited once');
select pg_temp.assert_true((select status<>'ready_for_sage' from public.monthly_control_drafts where id=(select id from cm3_before)),'draft is not ready for Sage after source change');
select pg_temp.assert_true((select count(*)=2 from public.work_session_correction_requests where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and status='approved'),'both correction events remain traceable');

rollback;
select 'phase_cm3_correction_invalidation: OK' as result;
