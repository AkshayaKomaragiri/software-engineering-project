# Workout Logging and weekly goal — notes (Anshika)

Took over from David on Dec 5. Covers FR-01, FR-02 (through the store), FR-03, FR-05, UC-01, UC-02 and UC-06.

## What is in the code

| File | What it does |
|---|---|
| `rep_rank/lib/workout/components/logging/rep_rank_workout_logging_service.dart` | Real `WorkoutLoggingService`: record, edit, soft delete, today's workout, history, one workout, previous performance |
| `rep_rank/lib/workout/components/logging/entry_validation.dart` | UC-01 A3 validation: weight > 0 and ≤ 2000 (decimals ok), sets 1–50, reps 1–100 (whole numbers) |
| `rep_rank/lib/workout/components/goals/rep_rank_weekly_goal_service.dart` | Real `WeeklyGoalService`: goal 1–7 or none, Monday–Sunday week, a session = a date with a live entry |
| `rep_rank/lib/workout/components/local_store/workout_store.dart` | `WorkoutRecords` / `WorkoutStore` interface the services and Sync need, plus `InMemoryWorkoutStore` |
| `rep_rank/lib/workout/workout_services.dart` | `buildWorkoutServices`: opens the account's store, creates the services and Sync, registers cleanup, syncs after sign-in |
| `rep_rank/lib/main.dart` | Passes `workoutServicesBuilder`, so the app no longer shows "Workout services are unavailable" |

Tests: `rep_rank/test/logging/` (T-LOG-01–11), `rep_rank/test/goals/` (T-GOAL-01–06), `rep_rank/test/workout_services_test.dart` (T-WIRE-01–03).

## For the SQLite store (Laxmi)

Implement `WorkoutStore` (in `workout_store.dart`). It is `WorkoutRecords` plus the `SyncLocalStore` methods Sync already uses. Rules:

- Reads return live entries only; a session with no live entries is not returned. `buildSessions()` does this grouping and can be reused.
- `save(record)` writes the entry, creates its session if missing and marks it pending, in **one transaction**. Use update-then-insert, not `INSERT OR REPLACE`.
- Deletes are soft (`deleted = 1`), so Sync can carry them.
- Settings (`readSetting` / `writeSetting`) hold the weekly goal under `weekly_goal`.
- One database file per account. Register its close on the scope inside `openStore`, before the services are built.

Then in `main.dart` change one line: `openStore: (_) => InMemoryWorkoutStore()` → your opener.

## Known limits until then

- The in-memory store loses unsynced workouts if the app is closed while offline. Synced workouts come back from the cloud at the next sign-in.
- The weekly goal is stored on the device only; it is not synced (the cloud `workout_goal` table is unused).
- Two sessions can exist for one date if two devices start a workout the same day before syncing. Both show in History; the goal counts the date once.
