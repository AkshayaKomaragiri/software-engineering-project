-- Local only. Run against the migrated workout database with Supabase CLI.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- Execute fixture assertions with the caller's normal privileges.
create function pg_temp.affected(statement text) returns bigint
language plpgsql security invoker as $$
declare count_changed bigint;
begin
  execute statement;
  get diagnostics count_changed = row_count;
  return count_changed;
end;
$$;

create function pg_temp.is_denied(statement text) returns boolean
language plpgsql security invoker as $$
begin
  execute statement;
  return false;
exception when insufficient_privilege then
  return true;
end;
$$;

-- Fixture setup stands in for Auth inserting users. The actual trigger runs.
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-4000-8000-000000000001', 'fixture-a@example.test', '{"display_name":"Fixture A"}'),
  ('00000000-0000-4000-8000-000000000002', 'fixture-b@example.test', '{}');
insert into public.exercises (exercise_id, exercise_name)
values ('00000000-0000-4000-8000-000000000003', 'Fixture exercise');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}', true) as claims \gset
insert into workout_goal (user_id, workout_goal) values ('00000000-0000-4000-8000-000000000001', 4);
insert into workout_sessions (session_id, user_id) values ('00000000-0000-4000-8000-000000000011', '00000000-0000-4000-8000-000000000001');
insert into exercise_log (exercise_log_id, session_id, exercise_id)
values ('00000000-0000-4000-8000-000000000012', '00000000-0000-4000-8000-000000000011', '00000000-0000-4000-8000-000000000003');
insert into set_log (set_log_id, exercise_log_id, weight, repetitions)
values ('00000000-0000-4000-8000-000000000013', '00000000-0000-4000-8000-000000000012', 100, 5);
reset role;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000000002","role":"authenticated"}', true) as claims \gset
insert into workout_goal (user_id, workout_goal) values ('00000000-0000-4000-8000-000000000002', 4);
insert into workout_sessions (session_id, user_id) values ('00000000-0000-4000-8000-000000000021', '00000000-0000-4000-8000-000000000002');
insert into exercise_log (exercise_log_id, session_id, exercise_id)
values ('00000000-0000-4000-8000-000000000022', '00000000-0000-4000-8000-000000000021', '00000000-0000-4000-8000-000000000003');
insert into set_log (set_log_id, exercise_log_id, weight, repetitions)
values ('00000000-0000-4000-8000-000000000023', '00000000-0000-4000-8000-000000000022', 100, 5);
reset role;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000000002","role":"authenticated"}', true) as claims \gset
select is((select display_name from profiles where user_id = '00000000-0000-4000-8000-000000000002'), 'fixture-b', 'T13: email fallback for B');

select is((select count(*) from profiles where user_id = '00000000-0000-4000-8000-000000000002'), 1::bigint, 'profiles: B reads own row');
select is((select count(*) from profiles where user_id = '00000000-0000-4000-8000-000000000001'), 0::bigint, 'T10: profiles hides A from B');
select is(pg_temp.affected($q$update profiles set display_name = 'fixture changed' where user_id = '00000000-0000-4000-8000-000000000001'$q$), 0::bigint, 'profiles: B cannot update A');
select is(pg_temp.affected($q$delete from profiles where user_id = '00000000-0000-4000-8000-000000000001'$q$), 0::bigint, 'profiles: B cannot delete A');

select is((select count(*) from workout_goal where user_id = '00000000-0000-4000-8000-000000000002'), 1::bigint, 'workout_goal: B reads own row');
select is((select count(*) from workout_goal where user_id = '00000000-0000-4000-8000-000000000001'), 0::bigint, 'T10: workout_goal hides A from B');
select is(pg_temp.affected($q$update workout_goal set workout_goal = 5 where user_id = '00000000-0000-4000-8000-000000000001'$q$), 0::bigint, 'workout_goal: B cannot update A');
select is(pg_temp.affected($q$delete from workout_goal where user_id = '00000000-0000-4000-8000-000000000001'$q$), 0::bigint, 'workout_goal: B cannot delete A');

select is((select count(*) from workout_sessions where session_id = '00000000-0000-4000-8000-000000000021'), 1::bigint, 'workout_sessions: B reads own row');
select is((select count(*) from workout_sessions where session_id = '00000000-0000-4000-8000-000000000011'), 0::bigint, 'T10: workout_sessions hides A from B');
select is(pg_temp.affected($q$update workout_sessions set end_time = now() where session_id = '00000000-0000-4000-8000-000000000011'$q$), 0::bigint, 'workout_sessions: B cannot update A');
select is(pg_temp.affected($q$delete from workout_sessions where session_id = '00000000-0000-4000-8000-000000000011'$q$), 0::bigint, 'workout_sessions: B cannot delete A');

select is((select count(*) from exercise_log where exercise_log_id = '00000000-0000-4000-8000-000000000022'), 1::bigint, 'exercise_log: B reads own row');
select is((select count(*) from exercise_log where exercise_log_id = '00000000-0000-4000-8000-000000000012'), 0::bigint, 'T10: exercise_log hides A from B');
select is(pg_temp.affected($q$update exercise_log set deleted_at = now() where exercise_log_id = '00000000-0000-4000-8000-000000000012'$q$), 0::bigint, 'exercise_log: B cannot update A');
select is(pg_temp.affected($q$delete from exercise_log where exercise_log_id = '00000000-0000-4000-8000-000000000012'$q$), 0::bigint, 'exercise_log: B cannot delete A');

select is((select count(*) from set_log where set_log_id = '00000000-0000-4000-8000-000000000023'), 1::bigint, 'set_log: B reads own row');
select is((select count(*) from set_log where set_log_id = '00000000-0000-4000-8000-000000000013'), 0::bigint, 'T10: set_log hides A from B');
select is(pg_temp.affected($q$update set_log set repetitions = 7 where set_log_id = '00000000-0000-4000-8000-000000000013'$q$), 0::bigint, 'set_log: B cannot update A');
select is(pg_temp.affected($q$delete from set_log where set_log_id = '00000000-0000-4000-8000-000000000013'$q$), 0::bigint, 'set_log: B cannot delete A');

select is(pg_temp.affected($q$update profiles set display_name = 'Updated B' where user_id = '00000000-0000-4000-8000-000000000002'$q$), 1::bigint, 'B can update own display name');
select ok(pg_temp.is_denied($q$update profiles set user_id = '00000000-0000-4000-8000-000000000001' where user_id = '00000000-0000-4000-8000-000000000002'$q$), 'B cannot reassign own profile');
select ok(pg_temp.is_denied($q$insert into profiles (user_id, display_name) values ('00000000-0000-4000-8000-000000000050', 'Unauthorized')$q$), 'Clients cannot insert profiles');
select is(pg_temp.affected($q$delete from profiles where user_id = '00000000-0000-4000-8000-000000000002'$q$), 0::bigint, 'B cannot hard-delete own profile directly');

select ok(pg_temp.is_denied($q$insert into workout_goal (user_id, workout_goal) values ('00000000-0000-4000-8000-000000000001', 2)$q$), 'T11: B cannot insert a goal for A');
select ok(pg_temp.is_denied($q$insert into workout_sessions (session_id, user_id) values ('00000000-0000-4000-8000-000000000030', '00000000-0000-4000-8000-000000000001')$q$), 'T11: B cannot insert a session for A');
select ok(pg_temp.is_denied($q$insert into exercise_log (exercise_log_id, session_id, exercise_id) values ('00000000-0000-4000-8000-000000000031', '00000000-0000-4000-8000-000000000011', '00000000-0000-4000-8000-000000000003')$q$), 'T11: B cannot insert an exercise into A session');
select ok(pg_temp.is_denied($q$insert into set_log (set_log_id, exercise_log_id, weight, repetitions) values ('00000000-0000-4000-8000-000000000032', '00000000-0000-4000-8000-000000000012', 100, 5)$q$), 'T11: B cannot insert a set into A exercise');

select ok(pg_temp.is_denied($q$update workout_goal set user_id = '00000000-0000-4000-8000-000000000001' where user_id = '00000000-0000-4000-8000-000000000002'$q$), 'B cannot reassign own goal');
select ok(pg_temp.is_denied($q$update workout_sessions set user_id = '00000000-0000-4000-8000-000000000001' where session_id = '00000000-0000-4000-8000-000000000021'$q$), 'B cannot reassign own session');
select ok(pg_temp.is_denied($q$update exercise_log set session_id = '00000000-0000-4000-8000-000000000011' where exercise_log_id = '00000000-0000-4000-8000-000000000022'$q$), 'B cannot move exercise into A session');
select ok(pg_temp.is_denied($q$update set_log set exercise_log_id = '00000000-0000-4000-8000-000000000012' where set_log_id = '00000000-0000-4000-8000-000000000023'$q$), 'B cannot move set into A exercise');

select is((select count(*) from exercises where exercise_id = '00000000-0000-4000-8000-000000000003'), 1::bigint, 'Authenticated catalog read');
select ok(pg_temp.is_denied($q$insert into exercises (exercise_name) values ('Unauthorized')$q$), 'Authenticated catalog insert denied');
select is(pg_temp.affected($q$update exercises set exercise_name = 'Unauthorized' where exercise_id = '00000000-0000-4000-8000-000000000003'$q$), 0::bigint, 'Authenticated catalog update hidden');
select is(pg_temp.affected($q$delete from exercises where exercise_id = '00000000-0000-4000-8000-000000000003'$q$), 0::bigint, 'Authenticated catalog delete hidden');
reset role;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}', true) as claims \gset
select is((select display_name from profiles where user_id = '00000000-0000-4000-8000-000000000001'), 'Fixture A', 'T13: explicit metadata created profile and B did not change it');
select is((select workout_goal from workout_goal where user_id = '00000000-0000-4000-8000-000000000001'), 4, 'A goal unchanged');
select is((select count(*) from workout_sessions where user_id = '00000000-0000-4000-8000-000000000001' and end_time is null), 1::bigint, 'A session unchanged and no cross-account insert');
select is((select count(*) from exercise_log where session_id = '00000000-0000-4000-8000-000000000011' and deleted_at is null), 1::bigint, 'A exercise unchanged and no cross-account insert');
select is((select count(*) from set_log where exercise_log_id = '00000000-0000-4000-8000-000000000012' and repetitions = 5), 1::bigint, 'A set unchanged and no cross-account insert');
select is((select count(*) from workout_sessions where session_id = '00000000-0000-4000-8000-000000000030'), 0::bigint, 'T11: denied session was not created');
select is((select count(*) from exercise_log where exercise_log_id = '00000000-0000-4000-8000-000000000031'), 0::bigint, 'T11: denied exercise was not created');
select is((select count(*) from set_log where set_log_id = '00000000-0000-4000-8000-000000000032'), 0::bigint, 'T11: denied set was not created');
reset role;

-- Owner mutations and current deletion semantics on independent fixtures.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000000002","role":"authenticated"}', true) as claims \gset

select is(pg_temp.affected($q$update workout_goal set workout_goal = 6 where user_id = '00000000-0000-4000-8000-000000000002'$q$), 1::bigint, 'Owner can update goal');
select is(pg_temp.affected($q$update workout_sessions set deleted_at = now() where session_id = '00000000-0000-4000-8000-000000000021'$q$), 1::bigint, 'Owner can tombstone session');
select is((select count(*) from workout_sessions where session_id = '00000000-0000-4000-8000-000000000021' and deleted_at is not null), 1::bigint, 'Current RLS exposes own tombstoned session');
select is((select count(*) from exercise_log where session_id = '00000000-0000-4000-8000-000000000021' and deleted_at is null), 1::bigint, 'Current schema does not cascade tombstones');
select is(pg_temp.affected($q$update exercise_log set deleted_at = now() where exercise_log_id = '00000000-0000-4000-8000-000000000022'$q$), 1::bigint, 'Owner can tombstone exercise');
select is(pg_temp.affected($q$update set_log set repetitions = 8, deleted_at = now() where set_log_id = '00000000-0000-4000-8000-000000000023'$q$), 1::bigint, 'Owner can update and tombstone set');
select is(pg_temp.affected($q$delete from set_log where set_log_id = '00000000-0000-4000-8000-000000000023'$q$), 1::bigint, 'Owner can hard-delete own set');
insert into set_log (set_log_id, exercise_log_id, weight, repetitions)
values ('00000000-0000-4000-8000-000000000024','00000000-0000-4000-8000-000000000022',100,5);
select is(pg_temp.affected($q$delete from exercise_log where exercise_log_id = '00000000-0000-4000-8000-000000000022'$q$), 1::bigint, 'Owner can hard-delete own exercise');
select is((select count(*) from set_log where set_log_id = '00000000-0000-4000-8000-000000000024'), 0::bigint, 'Hard-deleting exercise removes child visibility');
insert into exercise_log (exercise_log_id, session_id, exercise_id)
values ('00000000-0000-4000-8000-000000000025','00000000-0000-4000-8000-000000000021','00000000-0000-4000-8000-000000000003');
select is(pg_temp.affected($q$delete from workout_sessions where session_id = '00000000-0000-4000-8000-000000000021'$q$), 1::bigint, 'Owner can hard-delete own session');
select is(pg_temp.affected($q$delete from workout_goal where user_id = '00000000-0000-4000-8000-000000000002'$q$), 1::bigint, 'Owner can hard-delete own goal');
reset role;

-- Privileged observation distinguishes actual cascades from RLS visibility.
select is((select count(*) from exercise_log where exercise_log_id = '00000000-0000-4000-8000-000000000025'), 0::bigint, 'Hard-deleting session physically cascades to exercise');
select is((select count(*) from set_log where set_log_id = '00000000-0000-4000-8000-000000000024'), 0::bigint, 'Hard-deleting exercise physically cascades to set');

set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true) as claims \gset
select is((select count(*) from profiles), 0::bigint, 'Anonymous profiles read returns no private rows');
select is((select count(*) from workout_goal), 0::bigint, 'Anonymous workout_goal read returns no private rows');
select is((select count(*) from workout_sessions), 0::bigint, 'Anonymous workout_sessions read returns no private rows');
select is((select count(*) from exercise_log), 0::bigint, 'Anonymous exercise_log read returns no private rows');
select is((select count(*) from set_log), 0::bigint, 'Anonymous set_log read returns no private rows');
select is((select count(*) from exercises where exercise_id = '00000000-0000-4000-8000-000000000003'), 1::bigint, 'Anonymous catalog read follows current public policy');
select ok(pg_temp.is_denied($q$insert into workout_sessions (user_id) values ('00000000-0000-4000-8000-000000000001')$q$), 'Anonymous workout insert denied');
reset role;

select * from finish();
rollback;
