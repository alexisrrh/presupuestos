begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;
select pg_temp.assert_true((select public = false from storage.buckets where id='work-documents'), 'bucket privado');
select pg_temp.assert_true((select count(*)=1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='work_documents_storage_select'), 'select policy exists');
select pg_temp.assert_true((select count(*)=1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='work_documents_storage_insert'), 'insert policy exists');
select pg_temp.assert_true((select relrowsecurity from pg_class where oid='storage.objects'::regclass), 'storage objects RLS enabled');
select pg_temp.assert_true(has_table_privilege('authenticated','storage.objects','insert'), 'authenticated has only upload table privilege');
select pg_temp.assert_true(not has_table_privilege('authenticated','storage.objects','update'), 'authenticated update denied');
select pg_temp.assert_true(not has_table_privilege('authenticated','storage.objects','delete'), 'authenticated delete denied');
select pg_temp.assert_true((select count(*)=1 from pg_indexes where schemaname='public' and tablename='work_documents' and indexname='work_documents_storage_path_unique'), 'storage path unique');
select 'phase_doc_obr1c_storage: OK' as result;
rollback;
