\set ON_ERROR_STOP on
begin;
create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if; end; $$;

-- Preparación administrativa ficticia.
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select set_config('request.jwt.claim.role','authenticated',true);

insert into public.labor_calendars
  (id,organization_id,name,timezone,territorial_scope,valid_from,created_by,updated_by)
values
  ('cc100000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','CAL-1C fixture','Europe/Madrid','company','2027-01-01','11111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111');
insert into public.labor_calendar_rules
  (calendar_id,organization_id,weekday,sequence_no,is_working_day,start_local,end_local,created_by,updated_by)
values
  ('cc100000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',1,1,true,'09:00','13:00','11111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111'),
  ('cc100000-0000-0000-0000-000000000001','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',1,2,true,'14:00','18:00','11111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111');
insert into public.labor_calendar_assignments
  (id,organization_id,worker_id,calendar_id,valid_from,created_by,updated_by)
values
  ('cc100000-0000-0000-0000-000000000011','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','cc100000-0000-0000-0000-000000000001','2027-01-01','11111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111');

select pg_temp.assert_true((select count(*) from public.get_effective_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2027-01-04'))=2,'returns both planned segments');
select pg_temp.assert_true((select bool_and(resolution_status='multiple_segments' and source='calendar_rule') from public.get_effective_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2027-01-04')),'labels split shift');

insert into public.labor_calendar_exceptions
  (organization_id,worker_id,calendar_id,local_date,exception_type,sequence_no,start_local,end_local,ends_next_day,reason,created_by,updated_by)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','cc100000-0000-0000-0000-000000000001','2027-01-05','shift_override',1,'22:00','06:00',true,'Turno nocturno ficticio','11111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111');
select pg_temp.assert_true((select ends_next_day and resolution_status='exception' from public.get_effective_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2027-01-05')),'preserves midnight exception');
select pg_temp.assert_true((select resolution_status='unknown_planning' from public.get_effective_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2027-01-06')),'missing weekday is unknown planning');

-- Employee can read own assignment, but cannot create or alter planning.
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-3333-3333-333333333333',true);
select pg_temp.assert_true((select count(*) from public.get_effective_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2','2027-01-04'))=2,'employee reads own effective calendar');
do $$ begin
  begin
    perform public.get_effective_labor_calendar('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','2027-01-04');
    raise exception 'FALLO: employee read another worker planning';
  exception when insufficient_privilege then null; end;
end $$;
do $$ begin
  begin
    insert into public.labor_calendars (organization_id,name,timezone,territorial_scope,valid_from,created_by,updated_by)
    values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','employee denied','Europe/Madrid','company','2027-01-01',auth.uid(),auth.uid());
    raise exception 'FALLO: employee created calendar';
  exception when insufficient_privilege then null; end;
end $$;

rollback;
select 'phase_cal1c_effective_calendar: OK' as result;
