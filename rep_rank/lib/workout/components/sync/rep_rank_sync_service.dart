// Author: Anshika
//
// Sync component (P2 6.3): exchanges the signed-in account's workout records
// with the cloud and reports sync status. Answers to FR-09, UC-05, ADR-02.
//
// One sync, in this order:
//   1. Pull every cloud record for the account.
//   2. Merge: a cloud copy replaces the local copy only if it is newer
//      (remoteWins). Records created on different devices are all kept.
//   3. Push every record still pending on this device.
// A failed sync leaves local records pending, so the next sync uploads them
// (the recovery case spike S-01 tested). The local save always stands.

import 'dart:async';

import '../../../components/auth/account_scope.dart';
import '../../domain/models.dart';
import '../service_contracts.dart';
import 'cloud_workout_records.dart';
import 'sync_local_store.dart';
import 'sync_record.dart';

class RepRankSyncService extends SyncService {
  RepRankSyncService({
    required this._scope,
    required this._local,
    CloudWorkoutRecords? cloud,
    DateTime Function()? clock,
  }) : _cloud = cloud,
       _clock = clock ?? DateTime.now,
       _status = SyncStatus(
         state: cloud == null ? SyncState.localOnly : SyncState.neverSynced,
       );

  /// Creates the service and registers its shutdown on [scope].
  ///
  /// Call this after the local store has registered its own cleanup. The
  /// scope runs cleanup newest first, so sync stops before SQLite closes.
  factory RepRankSyncService.attach({
    required AccountScope scope,
    required SyncLocalStore local,
    CloudWorkoutRecords? cloud,
    DateTime Function()? clock,
  }) {
    final service = RepRankSyncService(
      scope: scope,
      local: local,
      cloud: cloud,
      clock: clock,
    );
    scope.onClose(service.shutdown);
    return service;
  }

  static const failureMessage =
      'Sync failed. Your workouts are saved on this device and will upload '
      'next time.';
  static const _nothing = SyncResult(pulled: 0, pushed: 0);

  final AccountScope _scope;
  final SyncLocalStore _local;
  final CloudWorkoutRecords? _cloud;
  final DateTime Function() _clock;

  SyncStatus _status;
  Future<SyncResult>? _inFlight;
  Timer? _soon;
  bool _closed = false;

  @override
  SyncStatus get status => _status;

  bool get _active => !_closed && _scope.isActive;

  /// Runs one sync. Calls made while a sync is running share that sync.
  /// Throws [ServiceFailure] when the cloud cannot be reached; the status
  /// then reads [SyncState.failed] and the local records stay pending.
  @override
  Future<SyncResult> syncNow() {
    if (!_active) return Future.value(_nothing);
    return _inFlight ??= _run().whenComplete(() => _inFlight = null);
  }

  /// Asks for a sync shortly after a local save. Saves made close together
  /// share one sync. Failures only show in [status].
  void syncSoon([Duration delay = const Duration(seconds: 2)]) {
    if (!_active) return;
    _soon?.cancel();
    _soon = Timer(delay, () {
      unawaited(syncNow().then((_) {}, onError: (Object _) {}));
    });
  }

  /// Stops sync for this account: no new syncs, the timer is cancelled and
  /// any sync already running is allowed to finish. Safe to call twice.
  Future<void> shutdown() async {
    _closed = true;
    _soon?.cancel();
    final running = _inFlight;
    if (running == null) return;
    try {
      await running;
    } on Object {
      // The failure is already in the status; shutdown only waits for it.
    }
  }

  Future<SyncResult> _run() async {
    final cloud = _cloud;
    if (cloud == null) {
      _set(SyncStatus(state: SyncState.localOnly, pending: await _pending()));
      return _nothing;
    }
    _set(_withState(SyncState.syncing));
    try {
      final pulled = await _pull(cloud);
      final pushed = await _push(cloud);
      _set(
        SyncStatus(
          state: SyncState.upToDate,
          pending: await _pending(),
          lastSyncedAt: _clock(),
        ),
      );
      return SyncResult(pulled: pulled, pushed: pushed);
    } on Object {
      if (!_active) return _nothing;
      _set(_withState(SyncState.failed, pending: await _pending()));
      throw const ServiceFailure(failureMessage);
    }
  }

  /// Steps 1 and 2: take every cloud record that is newer than ours.
  Future<int> _pull(CloudWorkoutRecords cloud) async {
    var applied = 0;
    for (final remote in await cloud.fetchAll()) {
      if (!_active) break;
      final local = await _local.entryById(remote.id);
      final newer = remoteWins(
        localUpdatedAt: local?.updatedAt,
        remoteUpdatedAt: remote.updatedAt,
      );
      if (!newer || !_active) continue;
      await _local.applyRemote(remote);
      applied++;
    }
    return applied;
  }

  /// Step 3: upload what is still pending, then mark it synced.
  Future<int> _push(CloudWorkoutRecords cloud) async {
    var pushed = 0;
    for (final record in await _local.pendingRecords()) {
      if (!_active) break;
      await cloud.push(record);
      if (!_active) break;
      await _local.markSynced(record.id, record.updatedAt);
      pushed++;
    }
    return pushed;
  }

  Future<int> _pending() async {
    if (!_active) return _status.pending;
    try {
      return (await _local.pendingRecords()).length;
    } on Object {
      return _status.pending;
    }
  }

  SyncStatus _withState(SyncState state, {int? pending}) => SyncStatus(
    state: state,
    pending: pending ?? _status.pending,
    lastSyncedAt: _status.lastSyncedAt,
    message: state == SyncState.failed ? failureMessage : null,
  );

  void _set(SyncStatus next) {
    if (_closed) return;
    _status = next;
    notifyListeners();
  }
}
