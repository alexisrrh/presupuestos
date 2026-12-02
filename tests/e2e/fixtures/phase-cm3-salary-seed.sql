-- Fixture CM-3 aislada; solo datos ficticios y solo para el runner E2E.
begin;
delete from public.monthly_control_adjustments
 where draft_id in (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01');
delete from public.monthly_control_audit_log
 where draft_id in (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01');
delete from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01';
delete from public.worker_salary_reference_audit_log
 where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and salary_reference_id in (select id from public.worker_salary_references where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and valid_from='2027-01-01');
delete from public.worker_salary_references where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and valid_from='2027-01-01';
delete from public.worker_employment_audit_log
 where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'
   and employment_record_id in (select id from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and valid_from='2027-01-01');
delete from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and valid_from='2027-01-01';
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
insert into public.worker_employment_records
  (worker_id,organization_id,contract_type,contractual_hours,hire_date,valid_from,valid_to,version,change_reason,created_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','indefinido',40,'2026-01-01','2027-01-01','2027-12-31',1,'Fixture contractual CM-3','11111111-1111-1111-1111-111111111111');
insert into public.worker_salary_references
  (organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',1800.00,'2027-01-01','2027-01-31',1,'Fixture CM-3','11111111-1111-1111-1111-111111111111');
select public.prepare_monthly_control('2027-01-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid);
commit;
select 'phase-cm3-salary-seed: OK' as result;
