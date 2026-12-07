-- Rep Rank: tests for public.sync_exercise_entry (FR-09, ADR-02, CON-02)
-- Author: Anshika. Local only; same setup as workout_rls.test.sql.
-- Run with the Supabase CLI against the migrated local database:
--   supabase test db
-- Oracles: ADR-02 (last write wins, nothing lost), CON-02 / QAS-02 (no
-- cross-account writes), and Veda's PR #31 reviews (atomic, safe to retry,
-- no partial writes from NULL input or stale uploads).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(20);

-- Fixture users (the real profile trigger runs) and one catalog exercise.
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-4000-9000-000000000001', 'sync-a@example.test', '{}'),
  ('00000000-0000-4000-9000-000000000002', 'sync-b@example.test', '{}');
insert into public.exercises (exercise_id, exercise_name, slug)
values ('00000000-0000-4000-9000-000000000003', 'Sync fixture press', 'sync_fixture_press');

-- Act as user A.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-9000-000000000001","role":"authenticated"}', true) as claims \gset

-- T-SYNC-11: a first upload creates the session, the log and one row per set.
select is(
  sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
    '00000000-0000-4000-9000-000000000012', 'sync_fixture_press',
    '2026-12-01 15:00+00', '2026-12-01 15:00+00', false, 135, 3, 8),
  true, 'T-SYNC-11 ADR-02: first upload is stored');
select is((select count(*) from set_log where exercise_log_id = '00000000-0000-4000-9000-000000000012'),
  3::bigint, 'T-SYNC-11 FR-09: 3 sets stored as 3 set rows');

-- T-SYNC-12: sending the same version again (a retry) changes nothing.
select is(
  sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
    '00000000-0000-4000-9000-000000000012', 'sync_fixture_press',
    '2026-12-01 15:00+00', '2026-12-01 15:00+00', false, 135, 3, 8),
  false, 'T-SYNC-12 PR #31 review: a retry of the same version is ignored');
select is((select count(*) from set_log where exercise_log_id = '00000000-0000-4000-9000-000000000012'),
  3::bigint, 'T-SYNC-12: still exactly 3 sets after the retry');

-- T-SYNC-13: a newer version replaces the sets.
select is(
  sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
    '00000000-0000-4000-9000-000000000012', 'sync_fixture_press',
    '2026-12-01 15:00+00', '2026-12-01 16:00+00', false, 145, 2, 6),
  true, 'T-SYNC-13 ADR-02: a newer version is stored');
select results_eq(
  $q$select count(*)::int, max(weight)::numeric, max(repetitions) from set_log
     where exercise_log_id = '00000000-0000-4000-9000-000000000012'$q$,
  $q$values (2, 145.00::numeric, 6)$q$,
  'T-SYNC-13: the sets now match the newer version');

-- T-SYNC-14: an older version never overwrites a newer one.
select is(
  sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
    '00000000-0000-4000-9000-000000000012', 'sync_fixture_press',
    '2026-12-01 15:00+00', '2026-12-01 15:30+00', false, 99, 5, 5),
  false, 'T-SYNC-14 ADR-02: an older version is ignored');
select is((select max(weight) from set_log where exercise_log_id = '00000000-0000-4000-9000-000000000012'),
  145.00::numeric, 'T-SYNC-14: the newer weight is kept');

-- T-SYNC-15: if inserting the new sets fails, nothing changes (atomic).
-- 100000 does not fit set_log.weight NUMERIC(6,2), so the insert fails after
-- the old sets were already deleted inside the function.
select throws_ok(
  $q$select sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
       '00000000-0000-4000-9000-000000000012', 'sync_fixture_press',
       '2026-12-01 15:00+00', '2026-12-01 17:00+00', false, 100000, 4, 4)$q$,
  '22003', null, 'T-SYNC-15: a failing set insert raises an error');
select results_eq(
  $q$select count(*)::int, max(weight)::numeric from set_log
     where exercise_log_id = '00000000-0000-4000-9000-000000000012'$q$,
  $q$values (2, 145.00::numeric)$q$,
  'T-SYNC-15 PR #31 review: the old sets are still there, nothing half-written');
select is((select updated_at from exercise_log where exercise_log_id = '00000000-0000-4000-9000-000000000012'),
  '2026-12-01 16:00+00'::timestamptz, 'T-SYNC-15: the log kept its previous version');

-- T-SYNC-17: missing values are rejected and nothing is written.
select throws_ok(
  $q$select sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
       '00000000-0000-4000-9000-000000000041', 'sync_fixture_press',
       '2026-12-01 15:00+00', '2026-12-01 15:00+00', false, 100, null, 5)$q$,
  '22023', null, 'T-SYNC-17 PR #31 review: a NULL set count is rejected');
select is((select count(*) from exercise_log where exercise_log_id = '00000000-0000-4000-9000-000000000041'),
  0::bigint, 'T-SYNC-17: no exercise log was created for it');
select throws_ok(
  $q$select sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
       '00000000-0000-4000-9000-000000000041', 'sync_fixture_press',
       '2026-12-01 15:00+00', '2026-12-01 15:00+00', null, 100, 3, 5)$q$,
  '22004', null, 'T-SYNC-17: a NULL deleted flag is rejected');

-- T-SYNC-18: a stale upload that names a different session writes nothing.
select is(
  sync_exercise_entry('00000000-0000-4000-9000-000000000031', '2026-12-02 06:00+00',
    '00000000-0000-4000-9000-000000000012', 'sync_fixture_press',
    '2026-12-01 15:00+00', '2026-12-01 15:45+00', false, 120, 3, 5),
  false, 'T-SYNC-18 PR #31 review: a stale upload is rejected');
select is((select count(*) from workout_sessions where session_id = '00000000-0000-4000-9000-000000000031'),
  0::bigint, 'T-SYNC-18 ADR-02: no empty session was created by the rejected upload');

-- T-SYNC-19: a newer copy cannot move the entry to another session.
select throws_ok(
  $q$select sync_exercise_entry('00000000-0000-4000-9000-000000000032', '2026-12-02 06:00+00',
       '00000000-0000-4000-9000-000000000012', 'sync_fixture_press',
       '2026-12-01 15:00+00', '2026-12-01 19:00+00', false, 120, 3, 5)$q$,
  '22023', null, 'T-SYNC-19 ADR-02: an entry cannot move to another session');
select is((select count(*) from workout_sessions where session_id = '00000000-0000-4000-9000-000000000032'),
  0::bigint, 'T-SYNC-19: no empty session was created');

-- T-SYNC-16: user B cannot write into user A's session.
reset role;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-9000-000000000002","role":"authenticated"}', true) as claims \gset
select throws_ok(
  $q$select sync_exercise_entry('00000000-0000-4000-9000-000000000011', '2026-12-01 06:00+00',
       '00000000-0000-4000-9000-000000000021', 'sync_fixture_press',
       '2026-12-01 15:00+00', '2026-12-01 18:00+00', false, 50, 1, 1)$q$,
  '42501', null, 'T-SYNC-16 CON-02: B cannot add an entry to A''s session');

reset role;
select is((select count(*) from exercise_log where session_id = '00000000-0000-4000-9000-000000000011'),
  1::bigint, 'T-SYNC-16 QAS-02: A''s session still has only A''s entry');

select * from finish();
rollback;
