begin;
create or replace function pg_temp.assert_true(v boolean, m text) returns void language plpgsql as $$
begin if not v then raise exception '%', m; end if; end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);
select set_config('request.jwt.claim.role','authenticated',true);
insert into public.absence_types(id,organization_id,code,name,created_by)
values ('ad100000-0000-0000-0000-000000000002','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','e2e-cal1d-conflict','E2E CAL1D conflict','11111111-1111-1111-1111-111111111111')
on conflict (id) do nothing;
select public.create_absence_request('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1','ad100000-0000-0000-0000-000000000002','2026-12-21','2026-12-21','Europe/Madrid','conflict fixture');
do $$
declare r uuid;
begin
  select id into r from public.absence_requests where absence_type_id='ad100000-0000-0000-0000-000000000002' order by created_at desc limit 1;
  perform public.resolve_absence_request(r,1,'approved','first');
  begin
    perform public.resolve_absence_request(r,1,'rejected','stale');
    raise exception 'stale resolution unexpectedly succeeded';
  exception when sqlstate '40001' then
    perform pg_temp.assert_true(true,'SQL conflict preserved');
  end;
end $$;
rollback;
select 'phase_cal1d_conflict_http: OK' as result;
