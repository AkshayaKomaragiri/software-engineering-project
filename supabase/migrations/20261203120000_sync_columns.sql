-- Rep Rank: columns the Sync component needs (FR-09, ADR-02)
-- Author: Anshika. Proposed for review by Laxmi (owner of the cloud schema).
--
-- 1. updated_at on synced tables: the last-write-wins rule (ADR-02) compares
--    when each copy was last changed. Without it two devices cannot agree.
-- 2. created_at on exercise_log, so an entry keeps its original time.
-- 3. exercises.slug: the app identifies exercises by catalog id
--    ("bench_press"); the slug links that id to the cloud UUID.
-- 4. Seed the 80 exercises of the app catalog (rep_rank/lib/workout/
--    components/exercise/exercise_catalog.dart). Re-running is harmless.

alter table public.workout_sessions
  add column if not exists updated_at timestamptz not null default now();

alter table public.exercise_log
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

alter table public.exercises
  add column if not exists slug text unique;

insert into public.exercises (slug, exercise_name) values
  ('bench_press', 'Bench Press'),
  ('incline_bench_press', 'Incline Bench Press'),
  ('decline_bench_press', 'Decline Bench Press'),
  ('dumbbell_bench_press', 'Dumbbell Bench Press'),
  ('incline_dumbbell_press', 'Incline Dumbbell Press'),
  ('dumbbell_fly', 'Dumbbell Fly'),
  ('cable_fly', 'Cable Fly'),
  ('chest_press_machine', 'Machine Chest Press'),
  ('pec_deck', 'Pec Deck'),
  ('push_up', 'Push-Up'),
  ('weighted_push_up', 'Weighted Push-Up'),
  ('chest_dip', 'Chest Dip'),
  ('deadlift', 'Deadlift'),
  ('romanian_deadlift', 'Romanian Deadlift'),
  ('sumo_deadlift', 'Sumo Deadlift'),
  ('trap_bar_deadlift', 'Trap Bar Deadlift'),
  ('barbell_row', 'Barbell Row'),
  ('pendlay_row', 'Pendlay Row'),
  ('dumbbell_row', 'Dumbbell Row'),
  ('chest_supported_row', 'Chest Supported Row'),
  ('t_bar_row', 'T-Bar Row'),
  ('seated_cable_row', 'Seated Cable Row'),
  ('lat_pulldown', 'Lat Pulldown'),
  ('straight_arm_pulldown', 'Straight Arm Pulldown'),
  ('pull_up', 'Pull-Up'),
  ('chin_up', 'Chin-Up'),
  ('back_extension', 'Back Extension'),
  ('barbell_shrug', 'Barbell Shrug'),
  ('back_squat', 'Back Squat'),
  ('front_squat', 'Front Squat'),
  ('goblet_squat', 'Goblet Squat'),
  ('hack_squat', 'Hack Squat'),
  ('bulgarian_split_squat', 'Bulgarian Split Squat'),
  ('leg_press', 'Leg Press'),
  ('walking_lunge', 'Walking Lunge'),
  ('reverse_lunge', 'Reverse Lunge'),
  ('step_up', 'Step-Up'),
  ('leg_extension', 'Leg Extension'),
  ('leg_curl', 'Lying Leg Curl'),
  ('seated_leg_curl', 'Seated Leg Curl'),
  ('hip_thrust', 'Hip Thrust'),
  ('good_morning', 'Good Morning'),
  ('calf_raise', 'Standing Calf Raise'),
  ('seated_calf_raise', 'Seated Calf Raise'),
  ('hip_abduction', 'Hip Abduction'),
  ('hip_adduction', 'Hip Adduction'),
  ('overhead_press', 'Overhead Press'),
  ('dumbbell_shoulder_press', 'Dumbbell Shoulder Press'),
  ('arnold_press', 'Arnold Press'),
  ('lateral_raise', 'Lateral Raise'),
  ('cable_lateral_raise', 'Cable Lateral Raise'),
  ('front_raise', 'Front Raise'),
  ('reverse_fly', 'Reverse Fly'),
  ('face_pull', 'Face Pull'),
  ('upright_row', 'Upright Row'),
  ('barbell_curl', 'Barbell Curl'),
  ('dumbbell_curl', 'Dumbbell Curl'),
  ('hammer_curl', 'Hammer Curl'),
  ('incline_dumbbell_curl', 'Incline Dumbbell Curl'),
  ('preacher_curl', 'Preacher Curl'),
  ('cable_curl', 'Cable Curl'),
  ('concentration_curl', 'Concentration Curl'),
  ('triceps_pushdown', 'Triceps Pushdown'),
  ('skull_crusher', 'Skull Crusher'),
  ('overhead_triceps_extension', 'Overhead Triceps Extension'),
  ('close_grip_bench_press', 'Close Grip Bench Press'),
  ('triceps_dip', 'Triceps Dip'),
  ('wrist_curl', 'Wrist Curl'),
  ('cable_crunch', 'Cable Crunch'),
  ('weighted_crunch', 'Weighted Crunch'),
  ('hanging_leg_raise', 'Hanging Leg Raise'),
  ('hanging_knee_raise', 'Hanging Knee Raise'),
  ('ab_wheel_rollout', 'Ab Wheel Rollout'),
  ('russian_twist', 'Russian Twist'),
  ('cable_woodchop', 'Cable Woodchop'),
  ('kettlebell_swing', 'Kettlebell Swing'),
  ('clean_and_press', 'Clean and Press'),
  ('power_clean', 'Power Clean'),
  ('thruster', 'Thruster'),
  ('snatch', 'Snatch')
on conflict (slug) do nothing;
