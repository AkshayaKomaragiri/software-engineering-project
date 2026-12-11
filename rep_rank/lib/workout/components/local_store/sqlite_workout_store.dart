import '../../domain/models.dart';
import '../sync/sqlite_sync_local_store.dart';
import '../sync/sync_record.dart';
import 'workout_records.dart' show SqliteWorkoutRecords;
import 'workout_store.dart';

/// One service-facing adapter over the active account's SQLite database.
class SqliteWorkoutStore implements WorkoutStore {
  SqliteWorkoutStore(this._records, this._sync);

  final SqliteWorkoutRecords _records;
  final SqliteSyncLocalStore _sync;

  @override
  Future<void> save(SyncRecord record) => _records.save(
    Session(
      id: record.entry.sessionId,
      userId: record.entry.userId,
      sessionDate: record.sessionDate,
      entries: const [],
    ),
    record.entry,
  );

  @override
  Future<void> saveSession(Session session) => _records.saveSession(session);

  @override
  Future<List<Session>> workoutHistory() => _records.workoutHistory();

  @override
  Future<Session?> workoutById(String sessionId) =>
      _records.workoutById(sessionId);

  @override
  Future<String?> readSetting(String key) => _records.readSetting(key);

  @override
  Future<void> writeSetting(String key, String? value) =>
      _records.writeSetting(key, value);

  @override
  Future<List<SyncRecord>> pendingRecords() => _sync.pendingRecords();

  @override
  Future<ExerciseEntry?> entryById(String entryId) => _sync.entryById(entryId);

  @override
  Future<bool> applyRemote(SyncRecord record) => _sync.applyRemote(record);

  @override
  Future<void> markSynced(SyncRecord uploadedRecord) =>
      _sync.markSynced(uploadedRecord);
}
