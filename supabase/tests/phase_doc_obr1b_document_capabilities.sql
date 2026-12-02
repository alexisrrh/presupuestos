begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;

select pg_temp.assert_true(not has_table_privilege('authenticated','public.work_documents','insert'), 'direct insert denied');
select pg_temp.assert_true(not has_table_privilege('authenticated','public.work_document_audit_log','insert'), 'direct audit insert denied');
select pg_temp.assert_true(not has_function_privilege('anon','public.create_work_document(jsonb)','execute'), 'anon create denied');

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select (public.create_work(jsonb_build_object(
  'organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
  'tender_id','eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1',
  'internal_identifier','DOC-OBR-1B-' || extract(epoch from clock_timestamp())::bigint,
  'name','Obra DOC-OBR-1B ficticia'
))->>'id') as work_id \gset

select (public.create_work_document(jsonb_build_object(
  'organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'work_id',:'work_id',
  'document_type','technical_project', 'title','Proyecto técnico 1B'
))->>'document_id') as technical_id \gset
select (public.create_work_document(jsonb_build_object(
  'organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'work_id',:'work_id',
  'document_type','billing', 'title','Factura ficticia 1B'
))->>'document_id') as financial_id \gset
select set_config('app.work_id', :'work_id', true);
select pg_temp.assert_true((select count(*)=1 from public.work_document_audit_log where document_id=:'technical_id'::uuid and document_type='technical_project' and result='allowed'), 'technical audit typed');
select pg_temp.assert_true((select count(*)=1 from public.work_document_audit_log where document_id=:'financial_id'::uuid and document_type='billing' and result='allowed'), 'financial audit typed');

select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
select pg_temp.assert_true((select count(*)=1 from public.work_documents where document_id=:'technical_id'::uuid), 'document manager reads technical');
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'financial_id'::uuid), 'document manager cannot read financial');
do $$ begin
  begin perform public.create_work_document(jsonb_build_object('organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','work_id',current_setting('app.work_id')::uuid,'document_type','billing','title','No autorizado')); raise exception 'financial create accepted';
  exception when others then if sqlstate not in ('42501','P0001') then raise; end if; end;
end $$;

select set_config('request.jwt.claim.sub','55555555-5555-5555-5555-555555555555',true);
select pg_temp.assert_true((select count(*)=1 from public.work_documents where document_id=:'financial_id'::uuid), 'financial capability reads financial');
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'technical_id'::uuid), 'financial capability does not read technical by default');
do $$ begin
  begin perform public.create_work_document(jsonb_build_object('organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','work_id',current_setting('app.work_id')::uuid,'document_type','billing','title','No escritura')); raise exception 'financial write accepted';
  exception when others then if sqlstate not in ('42501','P0001') then raise; end if; end;
end $$;

select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'technical_id'::uuid), 'employee denied');
select set_config('request.jwt.claim.sub','44444444-4444-4444-4444-444444444444',true);
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'technical_id'::uuid), 'foreign organization denied');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'technical_id'::uuid), 'unknown denied');

select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
select (public.create_work_document_version(:'technical_id'::uuid,jsonb_build_object('title','Proyecto 1B v2'),1))->>'version' as version;
select set_config('app.document_id', :'technical_id', true);
do $$ begin
  begin perform public.create_work_document_version(current_setting('app.document_id')::uuid,jsonb_build_object('title','Obsoleta'),1); raise exception 'stale accepted';
  exception when sqlstate 'PT409' then null; end;
end $$;
select pg_temp.assert_true((select count(*)=2 from public.work_document_audit_log where document_id=:'technical_id'::uuid), 'only confirmed versions audited');
select 'phase_doc_obr1b_document_capabilities: OK' as result;
rollback;
