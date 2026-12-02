-- LIC-1: SQL/RLS con identidades ficticias locales.
begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;
select pg_temp.assert_true(has_table_privilege('authenticated', 'public.tenders', 'select'), 'authenticated can read');
select pg_temp.assert_true(not has_table_privilege('anon', 'public.tenders', 'select'), 'anon cannot read');
select pg_temp.assert_true(has_function_privilege('authenticated', 'public.create_tender(jsonb)', 'execute'), 'create granted');
select pg_temp.assert_true(not has_function_privilege('anon', 'public.create_tender(jsonb)', 'execute'), 'anon create denied');
select pg_temp.assert_true(to_regclass('public.tender_audit_log') is not null, 'audit table exists');
select pg_temp.assert_true(exists (select 1 from pg_indexes where indexname = 'tenders_external_reference_unique'), 'duplicate index exists');
select set_config('app.lic1_org','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',true);
select set_config('app.lic1_owner','11111111-1111-1111-1111-111111111111',true);
select set_config('app.lic1_employee','33333333-3333-3333-3333-333333333333',true);
set local role supabase_admin;
insert into auth.users(id, instance_id, aud, role, email, created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
values
 ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'lic1-owner@example.test', now(), now(), '{}', '{}'),
 ('33333333-3333-3333-3333-333333333333', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'lic1-employee@example.test', now(), now(), '{}', '{}')
on conflict (id) do nothing;
insert into public.organizations(id, name, created_by) values (current_setting('app.lic1_org')::uuid, 'LIC-1 Fixture', current_setting('app.lic1_owner')::uuid) on conflict (id) do nothing;
insert into public.organization_members(organization_id,user_id,role,is_active)
values (current_setting('app.lic1_org')::uuid,current_setting('app.lic1_owner')::uuid,'owner',true),
       (current_setting('app.lic1_org')::uuid,current_setting('app.lic1_employee')::uuid,'employee',true)
on conflict (organization_id,user_id) do update set is_active=true;
insert into public.budgets(id, organization_id, budget_number, title, created_by)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1', current_setting('app.lic1_org')::uuid, 'LIC1-BUDGET', 'Presupuesto ficticio', current_setting('app.lic1_owner')::uuid)
on conflict (id) do nothing;
set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('app.lic1_owner'), true);
select (public.create_tender(jsonb_build_object('organization_id',current_setting('app.lic1_org'),'internal_identifier','LIC1-001','external_reference','EXP-001','contracting_body','Ayuntamiento Ficticio','title','Obra de prueba','budget_id','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1'))->>'id') as tender_id \gset
select set_config('app.lic1_tender', :'tender_id', true);
select pg_temp.assert_true((select status='study' and revision=1 from public.tenders where internal_identifier='LIC1-001'), 'owner creates tender');
select public.update_tender(:'tender_id'::uuid, jsonb_build_object('locality','Madrid'), 1);
select pg_temp.assert_true((select locality='Madrid' and revision=2 from public.tenders where internal_identifier='LIC1-001'), 'owner updates tender');
do $$ begin
  begin perform public.update_tender(current_setting('app.lic1_tender')::uuid, jsonb_build_object('title','Obsoleta'), 1); raise exception 'stale update accepted';
  exception when sqlstate 'PT409' then null; end;
end $$;
do $$ begin
  begin perform public.change_tender_status(current_setting('app.lic1_tender')::uuid, 'archived', 2); raise exception 'invalid transition accepted';
  exception when sqlstate '22023' then null; end;
end $$;
do $$ begin
  begin perform public.create_tender(jsonb_build_object('organization_id',current_setting('app.lic1_org'),'internal_identifier','LIC1-002','external_reference','EXP-001','contracting_body','Ayuntamiento Ficticio','title','Duplicado')); raise exception 'duplicate accepted';
  exception when unique_violation then null; end;
end $$;
select pg_temp.assert_true((select count(*)=2 from public.tender_audit_log where tender_id=current_setting('app.lic1_tender')::uuid), 'only confirmed operations audited');
select pg_temp.assert_true(not has_table_privilege('authenticated','public.tenders','UPDATE'), 'direct update denied');
select set_config('request.jwt.claim.sub', current_setting('app.lic1_employee'), true);
select pg_temp.assert_true((select count(*)=0 from public.tenders), 'employee cannot read tenders');
select 'phase_lic1_tender_expedients: OK' as result;
rollback;
