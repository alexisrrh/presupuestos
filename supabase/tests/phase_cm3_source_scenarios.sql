\set ON_ERROR_STOP on
begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if;
end;
$$;

-- Fixtures dedicadas y reversibles: no se toca ningún registro fuera de CM-3.
reset role;
delete from public.work_session_correction_request_audit_log where request_id = 'cccccccc-cccc-cccc-cccc-cccccccccc31';
delete from public.work_session_correction_requests where id = 'cccccccc-cccc-cccc-cccc-cccccccccc31';
delete from public.work_session_correction_request_audit_log where request_id = 'cccccccc-cccc-cccc-cccc-cccccccccc32';
delete from public.work_session_correction_requests where id = 'cccccccc-cccc-cccc-cccc-cccccccccc32';
delete from public.work_session_audit_log where work_session_id in ('cccccccc-cccc-cccc-cccc-cccccccccc31','cccccccc-cccc-cccc-cccc-cccccccccc32');
delete from public.work_sessions where id in ('cccccccc-cccc-cccc-cccc-cccccccccc31','cccccccc-cccc-cccc-cccc-cccccccccc32');
delete from public.monthly_control_audit_log where draft_id in (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-07-01');
delete from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-07-01';
delete from public.monthly_control_audit_log where draft_id = 'c3300000-0000-0000-0000-000000000010';
delete from public.monthly_control_adjustments where draft_id = 'c3300000-0000-0000-0000-000000000010';
delete from public.monthly_control_drafts where id = 'c3300000-0000-0000-0000-000000000010';
delete from public.worker_salary_reference_audit_log where salary_reference_id='cccccccc-cccc-cccc-cccc-cccccccccc31';
delete from public.worker_salary_references where id='cccccccc-cccc-cccc-cccc-cccccccccc31';
delete from public.worker_salary_reference_audit_log where salary_reference_id='cccccccc-cccc-cccc-cccc-cccccccccc32';
delete from public.worker_salary_references where id='cccccccc-cccc-cccc-cccc-cccccccccc32';

insert into public.worker_salary_references
 (id,organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
values
 ('cccccccc-cccc-cccc-cccc-cccccccccc31','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',1800,'2027-07-01','2027-07-31',11,'Referencia de escenarios CM-3','11111111-1111-1111-1111-111111111111');

insert into public.work_sessions
 (id,organization_id,worker_id,clock_in_at,clock_out_at,status,clock_in_actor_id)
values
 ('cccccccc-cccc-cccc-cccc-cccccccccc31','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','2027-07-10 08:00:00+02',null,'open','33333333-3333-3333-3333-333333333333'),
 ('cccccccc-cccc-cccc-cccc-cccccccccc32','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','2027-07-11 08:00:00+02','2027-07-11 12:00:00+02','closed','33333333-3333-3333-3333-333333333333');

insert into public.work_session_correction_requests
 (id,organization_id,worker_id,work_session_id,requester_id,kind,proposed_clock_in_at,reason,status)
values
 ('cccccccc-cccc-cccc-cccc-cccccccccc31','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','cccccccc-cccc-cccc-cccc-cccccccccc31','33333333-3333-3333-3333-333333333333','exit_forgotten','2027-07-10 08:00:00+02','Solicitud pendiente CM-3','pending');

update public.work_session_correction_requests
set status='approved', resolved_by='11111111-1111-1111-1111-111111111111', resolved_at='2027-07-12 10:00:00+02', created_at='2027-07-10 09:00:00+02', resolution_reason='Corrección aprobada CM-3'
where id='cccccccc-cccc-cccc-cccc-cccccccccc31';
insert into public.work_session_correction_requests
 (id,organization_id,worker_id,work_session_id,requester_id,kind,proposed_clock_in_at,reason,status)
values
 ('cccccccc-cccc-cccc-cccc-cccccccccc32','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','cccccccc-cccc-cccc-cccc-cccccccccc32','33333333-3333-3333-3333-333333333333','time_correction','2027-07-11 08:00:00+02','Solicitud pendiente CM-3 dos','pending');
update public.work_session_correction_requests set created_at='2027-07-11 09:00:00+02' where id='cccccccc-cccc-cccc-cccc-cccccccccc32';

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select public.prepare_monthly_control('2027-07-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid);
select pg_temp.assert_true(
  (select (prepared_summary->>'open_sessions')::int = 1
      and (prepared_summary->>'incomplete_sessions')::int = 1
      and (prepared_summary->>'pending_corrections')::int = 1
      and (prepared_summary->>'approved_corrections')::int = 1
   from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-07-01'),
  'open, incomplete and approved correction appear in summary');
select (public.submit_monthly_control_for_review((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-07-01'),1,'Enviar a revisión CM-3'));
select (public.review_monthly_control((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-07-01'),2,'Revisión CM-3'));
reset role;
update public.worker_salary_references set gross_amount=1900 where id='cccccccc-cccc-cccc-cccc-cccccccccc31';
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select public.prepare_monthly_control('2027-07-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid);
select pg_temp.assert_true((select status='needs_review' from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-07-01'),'salary source change marks reviewed draft stale');
select pg_temp.assert_true((select count(*) >= 1 from public.monthly_control_audit_log where action='stale_detected' and worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),'stale salary change audited');
select pg_temp.assert_true((select gross_amount=1900 from public.worker_salary_references where id='cccccccc-cccc-cccc-cccc-cccccccccc31'),'new salary source retained');

-- Ajuste posterior y cambio contractual también invalidan una revisión previa.
reset role;
insert into public.worker_salary_references
 (id,organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
values
 ('cccccccc-cccc-cccc-cccc-cccccccccc32','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',1800,'2027-08-01','2027-08-31',12,'Referencia agosto CM-3','11111111-1111-1111-1111-111111111111');
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select public.prepare_monthly_control('2027-08-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid);
select (public.submit_monthly_control_for_review((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-08-01'),1,'Enviar agosto'));
select (public.review_monthly_control((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-08-01'),2,'Revisar agosto'));
select public.add_monthly_control_estimate_adjustment((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-08-01'),'Ajuste posterior',5,'increase',true,'Ajuste tras revisión',3);
select pg_temp.assert_true((select status='needs_review' from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-08-01'),'post-review adjustment requires review');
reset role;
update public.worker_employment_records set contractual_hours=39 where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and valid_from='2027-01-01';
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select public.prepare_monthly_control('2027-08-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid);
select pg_temp.assert_true((select status='needs_review' from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-08-01'),'contract source change requires review');

rollback;
select 'phase_cm3_source_scenarios: OK' as result;
