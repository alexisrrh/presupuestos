\set ON_ERROR_STOP on
begin;

create function pg_temp.assert_true(p_ok boolean, p_message text)
returns void language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'FALLO: %', p_message; end if;
end;
$$;

-- Solo en el entorno E2E aislado, con las identidades ficticias de su seed.
insert into public.work_sessions (id, organization_id, worker_id, clock_in_at, status, clock_in_actor_id)
values ('b8a7f806-1f3a-4258-9d65-a318518a4e41','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
        '2026-07-31 08:04:23+02','open','33333333-3333-3333-3333-333333333333');

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-1111-1111-111111111111',true);

create temp table july_before as
select public.prepare_monthly_control('2026-07-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card;
create temp table august_before as
select public.prepare_monthly_control('2026-08-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card;

select public.submit_monthly_control_for_review((card->>'draft_id')::uuid,(card->>'draft_revision')::int)
from july_before;
select public.review_monthly_control(d.id,d.revision)
from public.monthly_control_drafts d join july_before b on d.id=(b.card->>'draft_id')::uuid;

reset role;
insert into public.work_session_correction_requests
  (id, organization_id, worker_id, requester_id, kind, proposed_clock_in_at, proposed_clock_out_at, reason, created_at, work_session_id, expected_session_revision)
values
  ('b8a7f806-1f3a-4258-9d65-a318518a4e40','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
   '33333333-3333-3333-3333-333333333333','exit_forgotten','2026-07-31 08:04:23+02','2026-07-31 17:00+02',
   'Salida del viernes comunicada el lunes (solo E2E)','2026-08-03 08:20+02',
   'b8a7f806-1f3a-4258-9d65-a318518a4e41',
   (select revision from public.work_sessions where id='b8a7f806-1f3a-4258-9d65-a318518a4e41'));

set local role authenticated;
create temp table july_after as
select public.prepare_monthly_control('2026-07-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card;
create temp table august_after as
select public.prepare_monthly_control('2026-08-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card;

select pg_temp.assert_true(
  (select (a.card->>'pending_corrections')::int = (b.card->>'pending_corrections')::int + 1
     and a.card->>'priority' = 'needs_review'
     and a.card->>'draft_status' = 'needs_review'
     and a.card->>'source_fingerprint' <> b.card->>'source_fingerprint'
   from july_after a cross join july_before b),
  'late Friday request appears in July and invalidates the reviewed draft');
select pg_temp.assert_true(
  (select a.card->>'pending_corrections' = b.card->>'pending_corrections'
     and a.card->>'source_fingerprint' = b.card->>'source_fingerprint'
   from august_after a cross join august_before b),
  'Monday submission does not affect August');
select pg_temp.assert_true(
  exists (select 1 from public.monthly_control_audit_log l
          join july_after a on l.draft_id=(a.card->>'draft_id')::uuid where l.action='stale_detected'),
  'change to previously reviewed month is audited');

select public.resolve_work_session_correction_request(
  'b8a7f806-1f3a-4258-9d65-a318518a4e40', 1, 'approved', 'Salida verificada por Administración');

select pg_temp.assert_true(
  (select (a.card->>'approved_corrections')::int = (b.card->>'approved_corrections')::int + 1
     and a.card->>'pending_corrections' = b.card->>'pending_corrections'
     and (a.card->>'registered_seconds')::numeric = (b.card->>'registered_seconds')::numeric + 32137
   from (select public.prepare_monthly_control('2026-07-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card) a
   cross join july_before b),
  'approved late correction stays in July');
select pg_temp.assert_true(
  (select created_at='2026-08-03 08:20+02'::timestamptz from public.work_session_correction_requests
   where id='b8a7f806-1f3a-4258-9d65-a318518a4e40'),
  'original submission timestamp is preserved');
reset role;
select pg_temp.assert_true(
  exists (select 1 from public.work_sessions where id='b8a7f806-1f3a-4258-9d65-a318518a4e41'
    and status='closed' and clock_in_at='2026-07-31 08:04:23+02' and clock_out_at='2026-07-31 17:00+02'),
  'approval preserves the original exact entry and records the real exit');

set local role authenticated;
create temp table november_before as
select public.prepare_monthly_control('2026-11-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card;
create temp table december_before as
select public.prepare_monthly_control('2026-12-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card;

reset role;
-- Dos tramos el mismo día, un turno que cruza mes.
insert into public.work_sessions (organization_id, worker_id, clock_in_at, clock_out_at, status)
select 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', a, b, 'closed'
from (values
 ('2026-11-27 08:00+01'::timestamptz, '2026-11-27 12:00+01'::timestamptz),
 ('2026-11-27 13:00+01', '2026-11-27 17:00+01'),
 ('2026-11-30 23:00+01', '2026-12-01 01:00+01')
) marks(a,b);

set local role authenticated;
select pg_temp.assert_true(
  (select (a.card->>'registered_seconds')::numeric = (b.card->>'registered_seconds')::numeric + 32400
     and (a.card->>'days_with_activity')::int = (b.card->>'days_with_activity')::int + 2
   from (select public.prepare_monthly_control('2026-11-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card) a
   cross join november_before b),
  'November reports 9 hours and 2 start dates');
select pg_temp.assert_true(
  (select (a.card->>'registered_seconds')::numeric = (b.card->>'registered_seconds')::numeric + 3600
     and a.card->>'days_with_activity' = b.card->>'days_with_activity'
   from (select public.prepare_monthly_control('2026-12-01','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2')->'workers'->0 as card) a
   cross join december_before b),
  'December reports only the hour after midnight and no extra entry');
rollback;
