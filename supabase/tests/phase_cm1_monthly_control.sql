\set ON_ERROR_STOP on
begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$ begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;

-- Fixtures ficticios y reversibles; nunca se ejecutan como prueba de RLS.
insert into public.worker_employment_records
  (worker_id,organization_id,contract_type,contractual_hours,collective_agreement,professional_category,hire_date,valid_from,valid_to,version,change_reason,created_by)
values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','indefinido',40,'Convenio E2E','Tecnico','2026-01-01','2026-01-01','2026-12-31',2,'fixture CM-1','11111111-1111-1111-1111-111111111111');

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='11111111-1111-1111-1111-111111111111'::uuid,'owner identity');

create temp table first_prepare as select public.prepare_monthly_control('2026-10-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid) as payload;
select pg_temp.assert_true((select jsonb_array_length(payload->'workers') from first_prepare)=1,'single worker response contract');
select pg_temp.assert_true((select (payload->'workers'->0->>'days_without_clocking_status')='not_determinable_without_work_calendar' from first_prepare),'no absentismo inferred without calendar');
select pg_temp.assert_true((select (payload->'workers'->0->>'contract_available')='true' from first_prepare),'contract source exposed');
select pg_temp.assert_true((select (payload->'workers'->0->>'estimation_available')='false' from first_prepare),'no salary estimate invented');
select pg_temp.assert_true((select (payload->'workers'->0->>'draft_status')='draft' from first_prepare),'draft created');
select pg_temp.assert_true((select count(*)=1 from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01'),'one draft per worker and period');

create temp table second_prepare as select public.prepare_monthly_control('2026-10-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid) as payload;
select pg_temp.assert_true((select (payload->'workers'->0->>'draft_revision')='1' from second_prepare),'preparation is idempotent');

select (public.submit_monthly_control_for_review((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01'),1,'Revisión inicial')).revision into temporary submitted_revision;
select pg_temp.assert_true((select revision=2 from submitted_revision),'submit increments revision once');
select (public.review_monthly_control((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01'),2,'Revisado')).revision into temporary reviewed_revision;
select pg_temp.assert_true((select revision=3 from reviewed_revision),'review increments revision once');

reset role;
create temp table session_before as select to_jsonb(s) as value from public.work_sessions s where s.worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' order by s.id;
insert into public.work_sessions(id,organization_id,worker_id,clock_in_at,clock_out_at,status,clock_in_actor_id,clock_out_actor_id)
values('c1100000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','2026-10-10 08:00+02','2026-10-10 16:00+02','closed','33333333-3333-3333-3333-333333333333','33333333-3333-3333-3333-333333333333');
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
create temp table stale_prepare as select public.prepare_monthly_control('2026-10-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid) as payload;
select pg_temp.assert_true((select (payload->'workers'->0->>'draft_status')='needs_review' from stale_prepare),'source change marks reviewed draft stale');
select pg_temp.assert_true((select (payload->'workers'->0->>'draft_revision')='4' from stale_prepare),'stale detection increments revision');
do $$ begin
  begin perform public.review_monthly_control((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01'),3,'stale'); raise exception 'FALLO: stale review accepted';
  exception when serialization_failure then null; end;
end $$;
select pg_temp.assert_true((select count(*)>=1 from public.monthly_control_audit_log where action='stale_detected'),'stale detection audited');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
do $$ begin
  begin perform public.add_monthly_control_adjustment((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01'),'Ajuste',10,'No autorizado'); raise exception 'FALLO: admin sin capacidad salarial aceptado';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select pg_temp.assert_true((select amount=10.25 from public.add_monthly_control_adjustment((select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01'),'Ajuste ficticio',10.25,'Motivo administrativo')),'owner adjustment accepted');
select pg_temp.assert_true((select status='needs_review' from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01'),'adjustment requires review');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
do $$ begin begin perform public.prepare_monthly_control('2026-10-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid); raise exception 'FALLO: employee prepared draft'; exception when insufficient_privilege then null; end; end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','44444444-4444-4444-4444-444444444444',true);
do $$ begin begin perform public.prepare_monthly_control('2026-10-01'::date,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'::uuid); raise exception 'FALLO: other org prepared draft'; exception when insufficient_privilege then null; end; end $$;
reset role;
set local role anon;
select set_config('request.jwt.claim.sub','',true);
do $$ begin begin perform public.prepare_monthly_control('2026-11-01'::date,null); raise exception 'FALLO: anon prepared drafts'; exception when insufficient_privilege then null; end; end $$;
reset role;

select pg_temp.assert_true((select count(*)=1 from public.work_sessions where id='c1100000-0000-0000-0000-000000000001'),'draft flow did not delete sessions');
select pg_temp.assert_true((select count(*)=1 from public.monthly_control_audit_log where action='prepared' and worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and draft_id=(select id from public.monthly_control_drafts where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1' and period_start='2026-10-01')),'preparation audit exists');
rollback;
select 'phase_cm1_monthly_control: OK' as result;
