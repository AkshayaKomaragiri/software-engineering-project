// Author: Anshika
//
// What Sync needs from the Local Store (P2 6.3, "Workout Records").
// The SQLite store implements this interface; the in-memory implementation
// below remains useful as a lightweight stand-in for other consumers.

import '../../domain/models.dart';
import 'sync_record.dart';

abstract interface class SyncLocalStore {
  /// Records saved or changed on this device that the cloud does not have.
  Future<List<SyncRecord>> pendingRecords();

  /// The stored copy of an entry, deleted entries included, or null.
  Future<ExerciseEntry?> entryById(String entryId);

  /// Stores a copy that came from the cloud if it is still newer locally.
  /// Returns whether it was applied. Creates the session if this device lacks
  /// it; an applied copy is not pending.
  Future<bool> applyRemote(SyncRecord record);

  /// Clears the pending flag only if the stored entry still matches the
  /// version that was uploaded.
  Future<void> markSynced(SyncRecord uploadedRecord);
}

/// Keeps records in memory. Used by tests, and as a stand-in until the
/// SQLite store is connected. Nothing here survives an app restart.
class InMemorySyncLocalStore implements SyncLocalStore {
  final Map<String, SyncRecord> _records = {};
  final Set<String> _pending = {};

  /// A save made in the app: stored and marked pending (ADR-02 local first).
  void saveLocal(SyncRecord record) {
    _records[record.id] = record;
    _pending.add(record.id);
  }

  /// Every stored record, deleted ones included.
  List<SyncRecord> get all => List.unmodifiable(_records.values);

  @override
  Future<List<SyncRecord>> pendingRecords() async => [
    for (final id in _pending) _records[id]!,
  ];

  @override
  Future<ExerciseEntry?> entryById(String entryId) async =>
      _records[entryId]?.entry;

  @override
  Future<bool> applyRemote(SyncRecord record) async {
    final stored = _records[record.id];
    if (stored != null && !record.updatedAt.isAfter(stored.updatedAt)) {
      return false;
    }
    _records[record.id] = record;
    _pending.remove(record.id);
    return true;
  }

  @override
  Future<void> markSynced(SyncRecord uploadedRecord) async {
    final current = _records[uploadedRecord.id];
    if (current != null && sameSyncRecordSnapshot(current, uploadedRecord)) {
      _pending.remove(uploadedRecord.id);
    }
  }
}
