# Sync component (FR-09) — Anshika

Author: Anshika · Branch: `dev/p3-sync-anshika` (from `dev/p3-auth-ui-tanishq`)

## What is here

| File | What it does |
|---|---|
| `rep_rank/lib/workout/components/sync/rep_rank_sync_service.dart` | `RepRankSyncService`: implements Tanishq's `SyncService` contract. Pull → last-write-wins merge → push, status for the UI, one sync at a time, `syncSoon()` after saves, shutdown on sign-out. |
| `.../sync/sync_record.dart` | `SyncRecord` (an entry + its session date) and the pure `remoteWins` rule (ADR-02; ties keep the local copy, T-7). |
| `.../sync/sync_local_store.dart` | `SyncLocalStore`: the four methods Sync needs from Shreya's SQLite store. `InMemorySyncLocalStore` stands in until hers is connected. |
| `.../sync/cloud_workout_records.dart` | `CloudWorkoutRecords` interface and `CloudUnavailable`. |
| `.../sync/supabase_cloud_workout_records.dart` | Supabase client: maps one app entry to `workout_sessions` → `exercise_log` → `set_log`. |
| `supabase/migrations/20261203120000_sync_columns.sql` | Adds `updated_at` (and `created_at` on `exercise_log`), `exercises.slug`, and seeds the 80 catalog exercises. **Needs Laxmi's review.** |
| `supabase/migrations/20261203180000_atomic_sync_upload.sql` | `sync_exercise_entry()`: uploads one entry in a single transaction, and ignores a copy that is not newer, so retries are safe. Rejects missing values and session changes before writing anything (from Veda's two reviews on PR #31). Runs as the signed-in user, so RLS still applies. |
| `supabase/tests/database/sync_entry.test.sql` | pgTAP tests T-SYNC-11 to T-SYNC-19 for that function on the real schema. T-SYNC-17–19 come from Veda's second review: NULL inputs are rejected, and a stale or session-changing upload writes nothing. |
| `rep_rank/test/sync/sync_service_test.dart` | T-SYNC-01 to T-SYNC-10. |

## Decisions this code assumes (record in §3.3 if they stand)

- **T-1 (sets):** the app keeps weight + set count + reps per entry. In the cloud each entry becomes one `exercise_log` row and one `set_log` row per set, all with the same weight and reps. This differs from the P2 domain model (a count) only in storage, not in what the user sees.
- **T-7 (conflicts):** last write wins per entry, by the device's `updated_at`. Ties keep the local copy. Device clock skew is a known limit (§4.6).
- **Exercise ids:** the app uses catalog slugs (`bench_press`); `exercises.slug` links them to cloud UUIDs.
- **Deletes are soft:** `exercise_log.deleted_at` is set and the set rows stay as history.

## Wiring it into the app

In the `workoutServicesBuilder(scope, auth)` factory, **after** Shreya's store has registered its cleanup:

```dart
final sync = RepRankSyncService.attach(
  scope: scope,
  local: sqliteStore, // Shreya's store, implementing SyncLocalStore
  cloud: SupabaseCloudWorkoutRecords(
    Supabase.instance.client,
    userId: scope.account.id,
  ),
);
```

`attach` registers `shutdown` on the scope. Scope cleanup runs newest first, so sync stops before SQLite closes. After each local save, call `sync.syncSoon()`. The UI already calls `syncNow()` after sign-in, on History pull-to-refresh and from Account → Sync now.

## Still open

| Item | Who | Needed for |
|---|---|---|
| Review and apply the migration | Laxmi | Real cloud sync |
| Implement `SyncLocalStore` on the SQLite store | Shreya (with Anshika) | Real local sync |
| Agree T-1 and T-7 as written above | Team | §3.3 |
| Two real devices, one account: save, edit on both, offline retry | Anshika | R6, Q-02, T-UI-M02 |
