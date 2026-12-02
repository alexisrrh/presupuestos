\set ON_ERROR_STOP on
select set_config('search_path','public,auth,priteca_private',false);

begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if;
end; $$;

set local role authenticated;

-- Dedicated fictitious calendar; the test is repeatable and leaves no rows.
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',false);
select set_config('request.jwt.claim.role','authenticated',false);
select set_config('request.path',null,false);

select pg_temp.assert_true(
  public.create_labor_calendar(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'CAL-1B HTTP contract',
    'Europe/Madrid',
    'company',
    null,
    '2027-02-01',
    null
  ) is not null,
  'owner creates CAL-1B calendar'
);

create temp table cal1b_fixture(id uuid) on commit drop;
insert into cal1b_fixture
select id from public.labor_calendars where name = 'CAL-1B HTTP contract';

do $$
declare
  v_id uuid;
begin
  select id into v_id
    from public.labor_calendars
   where name = 'CAL-1B HTTP contract';

  perform public.update_labor_calendar(
    v_id, 1, 'CAL-1B updated', 'Europe/Madrid', null, 'active', 'first update'
  );

  begin
    perform public.update_labor_calendar(
      v_id, 1, 'CAL-1B stale', 'Europe/Madrid', null, 'active', 'stale update'
    );
    raise exception 'FALLO: stale SQL update was accepted';
  exception
    when sqlstate '40001' then null;
  end;

  if (select revision from public.labor_calendars where id = v_id) <> 2 then
    raise exception 'FALLO: stale update changed revision';
  end if;
end;
$$;

select pg_temp.assert_true(
  (select count(*) from public.labor_calendar_audit_log where entity_type = 'calendar' and entity_id = (select id from cal1b_fixture) and action = 'updated' and revision = 2) = 1,
  'only confirmed calendar update is audited'
);

rollback;
select 'phase_cal1b_calendar_contract: OK' as result;
