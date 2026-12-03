// Author: Anshika
//
// What Sync needs from the cloud database (P2 6.3, "Cloud Workout Records").
// Keeping Supabase behind this interface lets the tests use a fake cloud.

import 'sync_record.dart';

abstract interface class CloudWorkoutRecords {
  /// Every record the signed-in account has in the cloud, deleted included.
  Future<List<SyncRecord>> fetchAll();

  /// Creates or replaces one record in the cloud.
  Future<void> push(SyncRecord record);
}

/// The cloud could not be reached or refused the request (UC-05 A5).
/// Local records are never lost because of it; they stay pending.
class CloudUnavailable implements Exception {
  const CloudUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'CloudUnavailable: $reason';
}
