// Author: Anshika
//
// What the Sync component moves between this device and the cloud: one
// exercise entry together with the date of the session it belongs to.

import '../../domain/models.dart';

class SyncRecord {
  const SyncRecord({required this.entry, required this.sessionDate});

  final ExerciseEntry entry;

  /// Calendar date of the entry's session (local time, midnight).
  final DateTime sessionDate;

  String get id => entry.id;
  DateTime get updatedAt => entry.updatedAt;
}

bool sameSyncRecordSnapshot(SyncRecord first, SyncRecord second) {
  final a = first.entry;
  final b = second.entry;
  return first.sessionDate == second.sessionDate &&
      a.id == b.id &&
      a.userId == b.userId &&
      a.sessionId == b.sessionId &&
      a.exerciseId == b.exerciseId &&
      a.weight == b.weight &&
      a.sets == b.sets &&
      a.reps == b.reps &&
      a.createdAt == b.createdAt &&
      a.updatedAt == b.updatedAt &&
      a.deleted == b.deleted;
}

/// ADR-02 last-write-wins rule for one record.
///
/// The cloud copy replaces the local copy only when it was changed later.
/// A record this device has never seen is always taken. On a tie the local
/// copy is kept (decision T-7), so a record never flips back and forth.
bool remoteWins({
  required DateTime? localUpdatedAt,
  required DateTime remoteUpdatedAt,
}) => localUpdatedAt == null || remoteUpdatedAt.isAfter(localUpdatedAt);

/// Midnight in local time for [value], so session dates compare by day.
DateTime dateOnly(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}
