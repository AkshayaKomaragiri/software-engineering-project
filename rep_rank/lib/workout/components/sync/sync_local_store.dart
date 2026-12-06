// Author: Anshika
//
// What Sync needs from the Local Store (P2 6.3, "Workout Records").
// Shreya's SQLite store implements this interface. Until it is merged, the
// in-memory version below stands in for it, and the unit tests use it too.

import '../../domain/models.dart';
import 'sync_record.dart';

abstract interface class SyncLocalStore {
  /// Records saved or changed on this device that the cloud does not have.
  Future<List<SyncRecord>> pendingRecords();

  /// The stored copy of an entry, deleted entries included, or null.
  Future<ExerciseEntry?> entryById(String entryId);

  /// Stores a copy that came from the cloud. It is already synced, so it is
  /// not pending. Creates the entry's session if this device lacks it.
  Future<void> applyRemote(SyncRecord record);

  /// Clears the pending flag, but only if the entry was not changed again
  /// after the version that was uploaded ([uploadedUpdatedAt]).
  Future<void> markSynced(String entryId, DateTime uploadedUpdatedAt);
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
  Future<List<SyncRecord>> pendingRecords() async =>
      [for (final id in _pending) _records[id]!];

  @override
  Future<ExerciseEntry?> entryById(String entryId) async =>
      _records[entryId]?.entry;

  @override
  Future<void> applyRemote(SyncRecord record) async {
    _records[record.id] = record;
    _pending.remove(record.id);
  }

  @override
  Future<void> markSynced(String entryId, DateTime uploadedUpdatedAt) async {
    if (_records[entryId]?.updatedAt == uploadedUpdatedAt) {
      _pending.remove(entryId);
    }
  }
}
