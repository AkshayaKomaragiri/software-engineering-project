// Author: Anshika
//
// What Workout Logging and the weekly goal need from the Local Store
// (P2 6.3, "Workout Records"). The SQLite store implements [WorkoutStore],
// which is this interface plus the one Sync already uses. Until it is
// merged, [InMemoryWorkoutStore] stands in for it and the tests use it.
//
// Rules every implementation must keep:
// - Reads return live entries only. A session with no live entries is not
//   returned at all (UC-02: history shows workouts, not empty dates).
// - [WorkoutRecords.save] writes the entry, creates its session if this
//   device does not have it yet, and marks the entry pending for Sync, all
//   in one transaction (shared build rules, ADR-02 local first).
// - Deletes are soft: a deleted entry is saved with `deleted = true`, so
//   Sync can carry the delete to other devices.

import '../../domain/models.dart';
import '../sync/sync_local_store.dart';
import '../sync/sync_record.dart';

abstract interface class WorkoutRecords {
  /// Every session with at least one live entry, newest date first.
  /// Entries inside a session are oldest first.
  Future<List<Session>> workoutHistory();

  /// One session with its live entries, or null if it has none.
  Future<Session?> workoutById(String sessionId);

  /// Saves a local change and marks it pending for Sync (one transaction).
  Future<void> save(SyncRecord record);

  /// Saves a new session and marks all its exercises pending in one transaction.
  Future<void> saveSession(Session session);

  Future<String?> readSetting(String key);

  /// Stores [value] under [key]; null removes the setting.
  Future<void> writeSetting(String key, String? value);
}

/// The one store each account gets: what the services need plus what Sync
/// needs. Opened per account and closed with the account scope (CON-02).
abstract interface class WorkoutStore
    implements WorkoutRecords, SyncLocalStore {}

/// Keeps one account's records in memory. Nothing survives an app restart,
/// so the app relies on Sync to bring records back until SQLite is merged.
class InMemoryWorkoutStore extends InMemorySyncLocalStore
    implements WorkoutStore {
  final Map<String, String> _settings = {};

  @override
  Future<void> save(SyncRecord record) async => saveLocal(record);

  @override
  Future<void> saveSession(Session session) async {
    for (final entry in session.entries) {
      saveLocal(SyncRecord(entry: entry, sessionDate: session.sessionDate));
    }
  }

  @override
  Future<List<Session>> workoutHistory() async => buildSessions(all);

  @override
  Future<Session?> workoutById(String sessionId) async {
    for (final session in buildSessions(all)) {
      if (session.id == sessionId) return session;
    }
    return null;
  }

  @override
  Future<String?> readSetting(String key) async => _settings[key];

  @override
  Future<void> writeSetting(String key, String? value) async {
    if (value == null) {
      _settings.remove(key);
    } else {
      _settings[key] = value;
    }
  }
}

/// Groups stored records into sessions using the store rules above. Pure,
/// so any store implementation can reuse it and it can be tested directly.
List<Session> buildSessions(Iterable<SyncRecord> records) {
  final dates = <String, DateTime>{};
  final entries = <String, List<ExerciseEntry>>{};
  for (final record in records) {
    final entry = record.entry;
    if (entry.deleted) continue;
    dates.putIfAbsent(entry.sessionId, () => record.sessionDate);
    entries.putIfAbsent(entry.sessionId, () => []).add(entry);
  }
  final sessions = [
    for (final id in entries.keys)
      Session(
        id: id,
        userId: entries[id]!.first.userId,
        sessionDate: dates[id]!,
        entries: entries[id]!..sort(_oldestFirst),
      ),
  ];
  sessions.sort(_newestSessionFirst);
  return sessions;
}

int _oldestFirst(ExerciseEntry a, ExerciseEntry b) =>
    a.createdAt.compareTo(b.createdAt);

int _newestSessionFirst(Session a, Session b) {
  final byDate = b.sessionDate.compareTo(a.sessionDate);
  if (byDate != 0) return byDate;
  return b.entries.last.createdAt.compareTo(a.entries.last.createdAt);
}
