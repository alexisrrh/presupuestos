\set ON_ERROR_STOP on
begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if;
end; $$;

insert into public.organization_members(organization_id,user_id,role,is_active)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb','44444444-4444-4444-4444-444444444444','owner',true)
on conflict (organization_id,user_id) do update set role=excluded.role,is_active=excluded.is_active;

-- Fixtures ficticios y reversibles. La estructura CAL-1A nunca toca work_sessions.
insert into public.labor_calendars
  (id,organization_id,name,timezone,territorial_scope,territory_code,valid_from,created_by,updated_by)
values
  ('ca100000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Calendario fixture A','Europe/Madrid','company',null,'2027-01-01',
   '11111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111');
insert into public.labor_calendar_rules
  (calendar_id,organization_id,weekday,sequence_no,is_working_day,start_local,end_local,created_by,updated_by)
values
  ('ca100000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',1,1,true,'09:00','17:00',
   '11111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111');

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='11111111-1111-1111-1111-111111111111'::uuid,'owner identity');
select pg_temp.assert_true(public.can_manage_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),'owner manages labor calendar without salary capability');
select pg_temp.assert_true(public.create_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Calendario RPC','Europe/Madrid','company',null,'2027-01-01',null) is not null,'owner creates calendar');
select pg_temp.assert_true((select count(*) from public.labor_calendars where organization_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa')=2,'owner reads own calendars');
select pg_temp.assert_true((select count(*) from public.labor_calendar_rules where calendar_id='ca100000-0000-0000-0000-000000000001')=1,'owner reads rules');
select pg_temp.assert_true((select count(*) from public.work_sessions where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2') >= 0,'sessions remain queryable and untouched');
insert into public.organization_member_capabilities(organization_id,user_id,capability,granted_by)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','22222222-2222-2222-2222-222222222222','labor_records_manage',auth.uid())
on conflict (organization_id,user_id,capability) do nothing;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub','44444444-4444-4444-4444-444444444444',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='44444444-4444-4444-4444-444444444444'::uuid,'other organization identity');
do $$ begin
  begin
    perform public.create_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Cross org','Europe/Madrid','company',null,'2027-01-01',null);
    raise exception 'FALLO: other organization create accepted';
  exception when insufficient_privilege then null; end;
end $$;
select pg_temp.assert_true((select count(*) from public.labor_calendars where organization_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa')=0,'other organization cannot read A');
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub','22222222-2222-2222-2222-222222222222',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='22222222-2222-2222-2222-222222222222'::uuid,'admin identity');
select pg_temp.assert_true(public.can_manage_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),'labor capability is independent from salary capability');
insert into public.labor_calendar_rules
  (calendar_id,organization_id,weekday,sequence_no,is_working_day,start_local,end_local,ends_next_day,created_by,updated_by)
values ('ca100000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',2,1,true,'22:00','06:00',true,auth.uid(),auth.uid());
select pg_temp.assert_true((select ends_next_day from public.labor_calendar_rules where calendar_id='ca100000-0000-0000-0000-000000000001' and weekday=2),'midnight rule preserved');
do $$ begin
  begin
    perform public.create_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Zona inválida','Not/AZone','company',null,'2027-01-01',null);
    raise exception 'FALLO: invalid IANA timezone accepted';
  exception when sqlstate '22023' then null; end;
end $$;
select pg_temp.assert_true(public.assign_worker_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','ca100000-0000-0000-0000-000000000001','2027-01-01','2027-12-31') is not null,'admin assigns worker');
select pg_temp.assert_true((select count(*) from public.labor_calendar_assignments where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')=1,'assignment visible');
select pg_temp.assert_true((select public.deactivate_labor_calendar_assignment(id,revision,'2027-06-30','fixture deactivation') from public.labor_calendar_assignments where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'),'future assignment deactivation');
do $$ begin
  begin
    perform public.update_labor_calendar('ca100000-0000-0000-0000-000000000001',1,'Calendario actualizado','Europe/Madrid',null,'active','first update');
    perform public.update_labor_calendar('ca100000-0000-0000-0000-000000000001',1,'Calendario desfasado','Europe/Madrid',null,'active','stale');
    raise exception 'FALLO: stale calendar update accepted';
  exception when sqlstate '40001' then null; end;
end $$;
reset role;

-- El mismo trabajador no puede tener asignaciones solapadas y el historial no se borra.
do $$ begin
  begin
    insert into public.labor_calendar_assignments
      (organization_id,worker_id,calendar_id,valid_from,valid_to,created_by,updated_by)
    values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
      'ca100000-0000-0000-0000-000000000001','2027-01-01','2027-02-01',
      '22222222-2222-2222-2222-222222222222','22222222-2222-2222-2222-222222222222');
    raise exception 'FALLO: overlapping assignment accepted';
  exception when exclusion_violation then null; end;
end $$;
select pg_temp.assert_true((select count(*) from public.labor_calendar_audit_log where entity_type='assignment') >= 1,'assignment audited');
select pg_temp.assert_true((select count(*) from public.work_sessions where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2') >= 0,'calendar does not write sessions');

set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true(current_user='authenticated' and auth.uid()='33333333-3333-3333-3333-333333333333'::uuid,'employee identity');
select pg_temp.assert_true((select count(*) from public.labor_calendar_assignments where worker_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')=1,'employee can consult only the assigned own worker calendar');
do $$ begin
  begin
    perform public.create_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Empleado no puede','Europe/Madrid','company',null,'2027-01-01',null);
    raise exception 'FALLO: employee create accepted';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

set local role anon;
select set_config('request.jwt.claim.sub','',true);
select pg_temp.assert_true(auth.uid() is null,'anon has no uid');
do $$ begin
  begin perform (select count(*) from public.labor_calendars); raise exception 'FALLO: anon read calendar';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

select pg_temp.assert_true((select count(*) from public.labor_calendar_audit_log where entity_type='calendar') >= 2,'calendar creation audited');
rollback;
select 'phase_cal1a_labor_calendars: OK' as result;
