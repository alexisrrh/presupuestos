-- OBR-1: obras adjudicadas, RLS, auditoría y revisión optimista.
begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;
select pg_temp.assert_true(to_regclass('public.works') is not null, 'works table exists');
select pg_temp.assert_true(to_regclass('public.work_audit_log') is not null, 'audit table exists');
select pg_temp.assert_true(has_function_privilege('authenticated','public.create_work(jsonb)','execute'), 'create granted');
select pg_temp.assert_true(not has_function_privilege('anon','public.create_work(jsonb)','execute'), 'anon create denied');
select pg_temp.assert_true(not has_table_privilege('authenticated','public.works','insert'), 'direct insert denied');
insert into public.tenders (id, organization_id, internal_identifier, title, status, created_by)
values
 ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','LIC-OBR-A','Licitación adjudicada E2E','awarded','11111111-1111-1111-1111-111111111111'),
 ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee2','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','LIC-OBR-N','Licitación no adjudicada E2E','submitted','11111111-1111-1111-1111-111111111111')
on conflict (id) do update set status=excluded.status;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select (public.create_work(jsonb_build_object('organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','tender_id','eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1','internal_identifier','OBR-E2E-001','work_code','E2E-001','name','Obra ficticia E2E','locality','Madrid'))->>'id') as work_id \gset
select pg_temp.assert_true((select status='draft' and revision=1 and tender_id='eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1'::uuid from public.works where id=:'work_id'::uuid), 'owner creates awarded work');
select pg_temp.assert_true((select count(*)=1 from public.work_audit_log where work_id=:'work_id'::uuid and action='created'), 'creation audited');
do $$ begin
  begin perform public.create_work(jsonb_build_object('organization_id','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','tender_id','eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee2','name','No adjudicada')); raise exception 'non-awarded accepted';
  exception when sqlstate '22023' then null; end;
end $$;
select public.update_work(:'work_id'::uuid,jsonb_build_object('execution_location','Lugar E2E'),1);
do $$ begin
  begin perform public.update_work(current_setting('app.obr_work',true)::uuid,jsonb_build_object('name','Obsoleta'),1); exception when others then null; end;
end $$;
select set_config('app.obr_work', :'work_id', true);
do $$ begin
  begin perform public.update_work(current_setting('app.obr_work')::uuid,jsonb_build_object('name','Obsoleta'),1); raise exception 'stale update accepted';
  exception when sqlstate 'PT409' then null; end;
end $$;
select public.change_work_status(:'work_id'::uuid,'planning',2);
select pg_temp.assert_true((select status='planning' and revision=3 from public.works where id=:'work_id'::uuid), 'status transition');
select public.change_work_status(:'work_id'::uuid,'archived',3);
select pg_temp.assert_true((select status='archived' from public.works where id=:'work_id'::uuid), 'logical archive');
select pg_temp.assert_true((select count(*)=4 from public.work_audit_log where work_id=:'work_id'::uuid), 'only confirmed operations audited');
select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
select pg_temp.assert_true((select count(*)=1 from public.works), 'authorized admin can read');
select set_config('request.jwt.claim.sub','55555555-5555-5555-5555-555555555555',true);
select pg_temp.assert_true((select count(*)=0 from public.works), 'admin without works capability cannot read');
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true((select count(*)=0 from public.works), 'employee cannot read');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);
select pg_temp.assert_true((select count(*)=0 from public.works), 'unknown user cannot read');
select 'phase_obr1_works: OK' as result;
rollback;
