-- Existing uniform entries have no set position and can still use the
-- original sync RPC. Mixed entries carry their positions across devices.
alter table public.set_log
  add column set_position integer check (set_position > 0);

create function public.sync_exercise_entry_sets(
  p_session_id uuid,
  p_session_start timestamptz,
  p_entry_id uuid,
  p_exercise_slug text,
  p_created_at timestamptz,
  p_updated_at timestamptz,
  p_deleted boolean,
  p_set_details jsonb
) returns boolean
language plpgsql
security invoker
set search_path = public
as $$
begin
  if p_deleted is distinct from true then
    if jsonb_typeof(p_set_details) is distinct from 'array' then
      raise exception 'Sets must be supplied as an array' using errcode = '22023';
    end if;
    if jsonb_array_length(p_set_details) not between 1 and 50 or exists (
      select 1
      from jsonb_to_recordset(p_set_details) as detail(weight numeric, repetitions integer)
      where weight is null or weight <= 0 or weight > 2000
         or repetitions is null or repetitions not between 1 and 100
    ) then
      raise exception 'Enter 1 to 50 valid sets' using errcode = '22023';
    end if;
  end if;

  -- Reuse account policies, version checks and the entry write. Replace the
  -- temporary set inside the same transaction, after the entry write wins.
  if not public.sync_exercise_entry(
    p_session_id, p_session_start, p_entry_id, p_exercise_slug,
    p_created_at, p_updated_at, p_deleted, 1, 1, 1
  ) then
    return false;
  end if;

  if not p_deleted then
    delete from set_log where exercise_log_id = p_entry_id;
    insert into set_log (exercise_log_id, weight, repetitions, set_position)
    select p_entry_id, (detail->>'weight')::numeric,
           (detail->>'repetitions')::integer, position::integer
    from jsonb_array_elements(p_set_details) with ordinality as sets(detail, position);
  end if;
  return true;
end;
$$;

revoke all on function public.sync_exercise_entry_sets(
  uuid, timestamptz, uuid, text, timestamptz, timestamptz, boolean, jsonb
) from public, anon;
grant execute on function public.sync_exercise_entry_sets(
  uuid, timestamptz, uuid, text, timestamptz, timestamptz, boolean, jsonb
) to authenticated;
