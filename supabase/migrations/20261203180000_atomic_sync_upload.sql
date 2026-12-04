-- Rep Rank: atomic, retry-safe upload of one exercise entry (FR-09, ADR-02)
-- Author: Anshika. Answers Veda's review on PR #31.
--
-- Before: the app uploaded an entry in four requests (session, exercise log,
-- delete old sets, insert new sets). If the last one failed, the cloud kept
-- an exercise log with no sets.
--
-- Now: one call to this function. Postgres runs a function in a single
-- transaction, so the session, the exercise log and its sets all change
-- together or not at all.
--
-- Retry-safe: the update only happens when the incoming copy is newer than
-- the stored one (last write wins, ADR-02). Sending the same version twice,
-- for example after a lost reply, changes nothing and returns false.
--
-- No partial writes from bad input (Veda's second review): every required
-- value must be present, so a NULL set count or NULL deleted flag is rejected
-- instead of slipping past the checks. A stale copy, or a copy that names a
-- different session, is rejected before anything is written, so neither can
-- leave an empty session behind.
--
-- SECURITY INVOKER: runs as the signed-in user, so the existing row-level
-- security policies still decide what that user may write (CON-02).

create or replace function public.sync_exercise_entry(
  p_session_id uuid,
  p_session_start timestamptz,
  p_entry_id uuid,
  p_exercise_slug text,
  p_created_at timestamptz,
  p_updated_at timestamptz,
  p_deleted boolean,
  p_weight numeric,
  p_sets integer,
  p_reps integer
) returns boolean
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_exercise_id uuid;
  v_stored_at timestamptz;
  v_stored_session uuid;
begin
  -- 1. Reject missing values. In SQL a check like "p_sets < 1" is NULL, not
  --    true, when p_sets is NULL, so NULLs must be tested explicitly.
  if p_session_id is null or p_session_start is null or p_entry_id is null
     or p_created_at is null or p_updated_at is null or p_deleted is null then
    raise exception 'A required value is missing' using errcode = '22004';
  end if;
  if not p_deleted and (p_sets is null or p_reps is null or p_weight is null
     or p_sets < 1 or p_reps < 1 or p_weight <= 0) then
    raise exception 'Sets, reps and weight must be positive' using errcode = '22023';
  end if;
  select exercise_id into v_exercise_id from exercises where slug = p_exercise_slug;
  if v_exercise_id is null then
    raise exception 'Unknown exercise %', p_exercise_slug using errcode = '22023';
  end if;

  -- 2. Before writing anything: reject a stale copy (last write wins,
  --    ADR-02), and refuse to move an entry to another session, which the
  --    app never does and which would leave an empty session behind.
  select updated_at, session_id into v_stored_at, v_stored_session
  from exercise_log where exercise_log_id = p_entry_id;
  if v_stored_at is not null and v_stored_at >= p_updated_at then
    return false; -- the cloud already has this version or a newer one
  end if;
  if v_stored_session is not null and v_stored_session <> p_session_id then
    raise exception 'An entry cannot move to another session' using errcode = '22023';
  end if;

  -- 3. Write the session, the exercise log and its sets.
  insert into workout_sessions (session_id, user_id, start_time)
  values (p_session_id, auth.uid(), p_session_start)
  on conflict (session_id) do nothing;

  insert into exercise_log as log
    (exercise_log_id, session_id, exercise_id, created_at, updated_at, deleted_at)
  values
    (p_entry_id, p_session_id, v_exercise_id, p_created_at, p_updated_at,
     case when p_deleted then p_updated_at end)
  on conflict (exercise_log_id) do update
    set exercise_id = excluded.exercise_id,
        updated_at  = excluded.updated_at,
        deleted_at  = excluded.deleted_at
    where log.updated_at < excluded.updated_at;

  if not found then
    -- Another upload stored a newer copy after step 2. Undo this call
    -- (including any session it created) so the client simply retries.
    raise exception 'Entry changed during upload' using errcode = '40001';
  end if;

  if not p_deleted then -- a deletion keeps the old sets as history
    delete from set_log where exercise_log_id = p_entry_id;
    insert into set_log (exercise_log_id, weight, repetitions)
    select p_entry_id, p_weight, p_reps from generate_series(1, p_sets);
  end if;
  return true;
end;
$$;

revoke all on function public.sync_exercise_entry(
  uuid, timestamptz, uuid, text, timestamptz, timestamptz, boolean, numeric, integer, integer
) from public, anon;
grant execute on function public.sync_exercise_entry(
  uuid, timestamptz, uuid, text, timestamptz, timestamptz, boolean, numeric, integer, integer
) to authenticated;
