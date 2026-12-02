begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;
select pg_temp.assert_true(to_regclass('public.work_documents') is not null, 'work_documents exists');
select pg_temp.assert_true(to_regclass('public.work_document_audit_log') is not null, 'audit exists');
select pg_temp.assert_true(not has_table_privilege('authenticated','public.work_documents','insert'), 'direct insert denied');
select pg_temp.assert_true(not has_function_privilege('anon','public.create_work_document(jsonb)','execute'), 'anon create denied');
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select (public.create_work(jsonb_build_object('organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','tender_id','eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1','internal_identifier','DOC-OBR-WORK','name','Obra documental E2E'))->>'id') as work_id \gset
select (public.create_work_document(jsonb_build_object('organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','work_id',:'work_id','document_type','technical_project','title','Proyecto ficticio E2E','original_name','proyecto.pdf','mime_type','application/pdf','byte_size','128'))->>'document_id') as document_id \gset
select pg_temp.assert_true((select version=1 and status='draft' from public.work_documents where document_id=:'document_id'::uuid), 'owner creates metadata');
select pg_temp.assert_true((select count(*)=1 from public.work_document_audit_log where document_id=:'document_id'::uuid and operation='created'), 'creation audited');
select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
select pg_temp.assert_true((select count(*)=1 from public.work_documents where document_id=:'document_id'::uuid), 'admin with manage reads');
select public.create_work_document_version(:'document_id'::uuid,jsonb_build_object('title','Proyecto v2'),1);
select pg_temp.assert_true((select version=2 and title='Proyecto v2' from public.work_documents where document_id=:'document_id'::uuid and version=2), 'version appended');
do $$ begin begin perform public.create_work_document_version(current_setting('app.missing',true)::uuid,'{}',1); exception when others then null; end; end $$;
select set_config('app.doc_id', :'document_id', true);
do $$ begin begin perform public.create_work_document_version(current_setting('app.doc_id')::uuid,jsonb_build_object('title','obsoleta'),1); raise exception 'stale accepted'; exception when sqlstate 'PT409' then null; end; end $$;
select pg_temp.assert_true((select count(*)=2 from public.work_document_audit_log where document_id=:'document_id'::uuid), 'only confirmed versions audited');
select set_config('request.jwt.claim.sub','55555555-5555-5555-5555-555555555555',true);
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'document_id'::uuid), 'admin without document capability denied');
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'document_id'::uuid), 'employee denied');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);
select pg_temp.assert_true((select count(*)=0 from public.work_documents where document_id=:'document_id'::uuid), 'unknown denied');
select 'phase_doc_obr1a_work_documents: OK' as result;
rollback;
