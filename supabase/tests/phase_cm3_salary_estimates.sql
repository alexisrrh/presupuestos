\set ON_ERROR_STOP on
begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if;
end;
$$;

-- Limpieza acotada a las fixtures CM-3 de 2027; no toca datos de otras fases.
delete from public.monthly_control_adjustments
 where draft_id in (select id from public.monthly_control_drafts where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2') and period_start between '2027-01-01' and '2027-03-01');
delete from public.monthly_control_audit_log
 where draft_id in (select id from public.monthly_control_drafts where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2') and period_start between '2027-01-01' and '2027-03-01');
delete from public.monthly_control_drafts where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2') and period_start between '2027-01-01' and '2027-03-01';
delete from public.worker_salary_reference_audit_log
 where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')
   and salary_reference_id in (select id from public.worker_salary_references where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2') and valid_from between '2027-01-01' and '2027-03-01');
delete from public.worker_salary_references where worker_id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2') and valid_from between '2027-01-01' and '2027-03-01';
delete from public.worker_employment_audit_log
 where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'
   and employment_record_id in (select id from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and valid_from='2027-01-01');
delete from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and valid_from='2027-01-01';

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select pg_temp.assert_true(current_user = 'authenticated' and auth.uid() = '11111111-1111-1111-1111-111111111111'::uuid, 'owner identity');

insert into public.worker_employment_records
  (worker_id,organization_id,contract_type,contractual_hours,hire_date,valid_from,valid_to,version,change_reason,created_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','indefinido',40,'2026-01-01','2027-01-01','2027-12-31',1,'Fixture contractual CM-3','11111111-1111-1111-1111-111111111111');

insert into public.worker_salary_references
  (organization_id, worker_id, pay_type, gross_amount, valid_from, valid_to, version, observations, created_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',1800.00,'2027-01-01','2027-01-31',1,'Referencia ficticia CM-3','11111111-1111-1111-1111-111111111111');

select public.prepare_monthly_control('2027-01-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid);
select pg_temp.assert_true(
  (select (public.get_monthly_control_estimate(id)->>'available')::boolean
   from public.monthly_control_drafts
   where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'monthly reference is available');
select pg_temp.assert_true(
  (select (public.get_monthly_control_estimate(id)->>'orientative_total')::numeric = 1800.00
   from public.monthly_control_drafts
   where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'monthly amount exact');

select public.add_monthly_control_estimate_adjustment(
  (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'Complemento ficticio', 125.35, 'increase', true, 'Motivo de prueba CM-3', 1);
select pg_temp.assert_true(
  (select (public.get_monthly_control_estimate(id)->>'orientative_total')::numeric = 1925.35
   from public.monthly_control_drafts
   where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'decimal adjustment exact');

select public.add_monthly_control_estimate_adjustment(
  (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'Nota informativa', 999.99, 'informational', false, 'No participa en el cálculo', 2);
select pg_temp.assert_true(
  (select (public.get_monthly_control_estimate(id)->>'orientative_total')::numeric = 1925.35
   from public.monthly_control_drafts
   where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'informational adjustment excluded');

select public.add_monthly_control_estimate_adjustment(
  (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'Descuento manual justificado', 50.10, 'decrease', true, 'Ajuste explícito de prueba', 3);
select pg_temp.assert_true(
  (select (public.get_monthly_control_estimate(id)->>'orientative_total')::numeric = 1875.25
   from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
  'negative adjustment is explicit and exact');

-- Una revisión obsoleta no añade un ajuste ni cambia el borrador.
do $$ begin
  begin
    perform public.add_monthly_control_estimate_adjustment(
      (select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'),
      'Obsoleto', 1, 'increase', true, 'No debe persistir', 1);
    raise exception 'FALLO: ajuste con revisión obsoleta aceptado';
  exception when serialization_failure then null;
  end;
end $$;
select pg_temp.assert_true((select count(*)=3 from public.monthly_control_adjustments where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),'stale adjustment has no row');

-- Dos vigencias salariales dentro del mes no se prorratean sin regla aprobada.
insert into public.worker_salary_references
  (organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',1800,'2027-04-01','2027-04-14',2,'Cambio de referencia ficticio','11111111-1111-1111-1111-111111111111'),
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',1950,'2027-04-15','2027-04-30',3,'Segundo cambio ficticio','11111111-1111-1111-1111-111111111111');
select public.prepare_monthly_control('2027-04-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid);
select pg_temp.assert_true(
  (select not (public.get_monthly_control_estimate(id)->>'available')::boolean
   from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-04-01'),
  'salary change inside month requires review');
select pg_temp.assert_true((select count(*)=3 from public.worker_salary_references where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),'salary history preserved');

do $$ begin
  begin
    insert into public.worker_salary_references
      (organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
    values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',2000,'2027-04-01','2027-04-30',3,'Versión duplicada','11111111-1111-1111-1111-111111111111');
    raise exception 'FALLO: versión salarial duplicada aceptada';
  exception when unique_violation then null;
  end;
end $$;

-- Contrato parcial, sin contrato y tarifa horaria no producen importes inventados.
insert into public.worker_salary_references
  (organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','monthly',1600,'2027-05-01','2027-05-31',1,'Sin contrato vigente','11111111-1111-1111-1111-111111111111');
select public.prepare_monthly_control('2027-05-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'::uuid);
select pg_temp.assert_true(
  (select not (public.get_monthly_control_estimate(id)->>'available')::boolean
   from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-05-01'),
  'missing contract blocks monthly estimate');
insert into public.worker_employment_records
 (worker_id,organization_id,contract_type,contractual_hours,hire_date,valid_from,valid_to,version,change_reason,created_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','temporal',20,'2027-06-01','2027-06-10','2027-06-20',1,'Contrato parcial CM-3','11111111-1111-1111-1111-111111111111');
insert into public.worker_salary_references
 (organization_id,worker_id,pay_type,gross_amount,valid_from,valid_to,version,observations,created_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','hourly',15,'2027-06-01','2027-06-30',2,'Tarifa horaria CM-3','11111111-1111-1111-1111-111111111111');
select public.prepare_monthly_control('2027-06-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'::uuid);
select pg_temp.assert_true(
  (select not (public.get_monthly_control_estimate(id)->>'available')::boolean
   from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-06-01'),
  'partial contract and hourly rate require validated hours');

-- Un trabajador sin referencia no recibe un cero ficticio.
select public.prepare_monthly_control('2027-02-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'::uuid);
select pg_temp.assert_true(
  (select not (public.get_monthly_control_estimate(id)->>'available')::boolean
   from public.monthly_control_drafts
   where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-02-01'),
  'missing salary is unavailable');

-- Una tarifa diaria no se interpreta como días pagables automáticamente.
insert into public.worker_salary_references
  (organization_id, worker_id, pay_type, gross_amount, valid_from, valid_to, version, observations, created_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','daily',90.00,'2027-03-01','2027-03-31',3,'Tarifa diaria ficticia','11111111-1111-1111-1111-111111111111');
select public.prepare_monthly_control('2027-03-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'::uuid);
select pg_temp.assert_true(
  (select (public.get_monthly_control_estimate(id)->>'available')::boolean = false
   from public.monthly_control_drafts
   where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' and period_start='2027-03-01'),
  'daily rate requires validated payable days');

-- La política de solapamiento impide dos vigencias incompatibles.
do $$
begin
  begin
    insert into public.worker_salary_references
      (organization_id, worker_id, pay_type, gross_amount, valid_from, valid_to, version, observations, created_by)
    values
      ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','monthly',1900.00,'2027-01-15','2027-02-15',4,'Solapamiento inválido','11111111-1111-1111-1111-111111111111');
    raise exception 'FALLO: solapamiento salarial aceptado';
  exception when exclusion_violation then null;
  end;
end;
$$;

-- Employee, otra organización y anon no pueden consultar importes.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
do $$ begin
  begin
    perform public.get_monthly_control_estimate((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'));
    raise exception 'FALLO: employee obtuvo estimación';
  exception when insufficient_privilege or no_data_found then null;
  end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','44444444-4444-4444-4444-444444444444',true);
do $$ begin
  begin
    perform public.get_monthly_control_estimate((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'));
    raise exception 'FALLO: otra organización obtuvo estimación';
  exception when insufficient_privilege or no_data_found then null;
  end;
end $$;
reset role;
set local role anon;
do $$ begin
  begin
    perform public.get_monthly_control_estimate((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2027-01-01'));
    raise exception 'FALLO: anon obtuvo estimación';
  exception when insufficient_privilege or no_data_found then null;
  end;
end $$;
reset role;

select pg_temp.assert_true((select count(*)=3 from public.worker_salary_reference_audit_log where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),'salary audit exists');
select pg_temp.assert_true((select count(*)=0 from public.work_sessions where id='cccccccc-cccc-cccc-cccc-ccccccccccc3'::uuid),'salary flow does not alter sessions');
rollback;
select 'phase_cm3_salary_estimates: OK' as result;
