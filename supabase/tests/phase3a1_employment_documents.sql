\set ON_ERROR_STOP on
begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if;
end; $$;

-- Fixtures ficticios y reversibles. No se toca Storage ni datos reales.
-- E2E-EMP ya está vinculado al employee ficticio de la organización A.
insert into public.worker_employment_records
  (worker_id, organization_id, contract_type, contractual_hours, hire_date, valid_from,
   professional_category, change_reason, created_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'indefinido',40,'2026-01-01','2026-01-01','tecnico','fixture 3A.1',
   '11111111-1111-1111-1111-111111111111');

insert into public.worker_documents
  (organization_id, worker_id, category, display_name, mime_type, byte_size, sha256,
   storage_path, status, created_by)
values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','contract',
  'Contrato ficticio.pdf','application/pdf',10,repeat('a',64),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2/contract/fixture.pdf',
  'published','11111111-1111-1111-1111-111111111111'),
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','payslip',
  'Nomina ficticia.pdf','application/pdf',10,repeat('b',64),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2/payslip/fixture.pdf',
  'published','11111111-1111-1111-1111-111111111111'),
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','certificate',
  'Certificado borrador.pdf','application/pdf',10,repeat('c',64),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2/certificate/draft.pdf',
  'draft','11111111-1111-1111-1111-111111111111');

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='11111111-1111-1111-1111-111111111111'::uuid,'owner identity');
select pg_temp.assert_true((select count(*) from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')>=1,'owner reads employment');
select pg_temp.assert_true((select count(*) from public.worker_documents where display_name in ('Contrato ficticio.pdf','Nomina ficticia.pdf','Certificado borrador.pdf'))=3,'owner reads fixture document metadata');
insert into public.organization_member_capabilities(organization_id,user_id,capability,granted_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','22222222-2222-2222-2222-222222222222','labor_records_manage',auth.uid()),
       ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','22222222-2222-2222-2222-222222222222','labor_documents_manage',auth.uid())
on conflict (organization_id,user_id,capability) do nothing;
do $$ begin
  begin delete from public.worker_documents; raise exception 'FALLO: owner delete accepted';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='22222222-2222-2222-2222-222222222222'::uuid,'admin identity');
select pg_temp.assert_true((select count(*) from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')>=1,'labor capability reads employment');
select pg_temp.assert_true((select count(*) from public.worker_documents where display_name in ('Contrato ficticio.pdf','Certificado borrador.pdf') and category <> 'payslip')=2,'labor capability excludes payroll');
select pg_temp.assert_true((select count(*) from public.worker_documents where display_name='Nomina ficticia.pdf' and category='payslip')=0,'payroll capability remains separate for labor admin');
do $$ begin
  begin insert into public.worker_document_audit_log(organization_id,worker_id,document_id,actor_id,operation,result)
    values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
      (select id from public.worker_documents where category='contract'),auth.uid(),'downloaded','allowed');
    raise exception 'FALLO: direct audit insert accepted';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='33333333-3333-3333-3333-333333333333'::uuid,'employee identity');
select pg_temp.assert_true((select count(*) from public.worker_documents where display_name in ('Contrato ficticio.pdf','Nomina ficticia.pdf'))=2,'employee sees only own published documents');
select pg_temp.assert_true((select count(*) from public.worker_documents where display_name='Certificado borrador.pdf' and status='draft')=0,'employee cannot see draft documents');
select pg_temp.assert_true((select count(*) from public.worker_employment_records where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')>=1,'employee sees own employment record');
reset role;

set local role anon;
select set_config('request.jwt.claim.sub','',true);
select pg_temp.assert_true(auth.uid() is null,'anon has no uid');
do $$ begin
  begin perform (select count(*) from public.worker_documents); raise exception 'FALLO: anon read documents';
  exception when insufficient_privilege then null; end;
  begin perform (select count(*) from public.worker_employment_records); raise exception 'FALLO: anon read employment';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- El historial es append-only y la vigencia temporal no puede solaparse.
do $$ begin
  begin
    insert into public.worker_employment_records
      (worker_id,organization_id,contract_type,contractual_hours,hire_date,valid_from,version,change_reason,created_by)
    values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','otro',40,'2026-01-01','2026-06-01',2,'overlap','11111111-1111-1111-1111-111111111111');
    raise exception 'FALLO: overlapping employment accepted';
  exception when exclusion_violation then null; end;
end $$;

select pg_temp.assert_true((select count(*) from public.worker_document_audit_log where document_id in (select id from public.worker_documents where display_name in ('Contrato ficticio.pdf','Nomina ficticia.pdf','Certificado borrador.pdf')))=3,'document operations are audited by the server trigger');
rollback;
select 'phase3a1_employment_documents: OK' as result;
