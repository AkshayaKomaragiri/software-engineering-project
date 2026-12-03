// Author: Anshika
//
// Sync component tests (FR-09, ADR-02, UC-05, R2, R6). Each test name starts
// with its test ID and the requirement or decision its oracle comes from,
// so the names go straight into the P3 test inventory (§4.3).
//
// Two "devices" share one fake cloud. Each device is an in-memory local
// store plus its own sync service in its own account scope.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/domain/models.dart' show Account;
import 'package:rep_rank/workout/components/sync/cloud_workout_records.dart';
import 'package:rep_rank/workout/components/sync/rep_rank_sync_service.dart';
import 'package:rep_rank/workout/components/sync/sync_local_store.dart';
import 'package:rep_rank/workout/components/sync/sync_record.dart';
import 'package:rep_rank/workout/domain/models.dart';

const _user = 'user-a';
final _day = DateTime(2026, 12, 1);
final _t1 = DateTime.utc(2026, 12, 1, 15);
final _t2 = DateTime.utc(2026, 12, 1, 16);
final _t3 = DateTime.utc(2026, 12, 1, 17);

/// A cloud kept in memory. [offline] makes every call fail like a lost
/// connection. [holdPushes] makes pushes wait until [release] is called.
class FakeCloud implements CloudWorkoutRecords {
  final Map<String, SyncRecord> records = {};
  bool offline = false;
  Completer<void>? _gate;
  int pushCount = 0;

  void holdPushes() => _gate = Completer<void>();
  void release() => _gate?.complete();

  @override
  Future<List<SyncRecord>> fetchAll() async {
    if (offline) throw const CloudUnavailable('offline');
    return records.values.toList();
  }

  @override
  Future<void> push(SyncRecord record) async {
    if (offline) throw const CloudUnavailable('offline');
    pushCount++;
    await _gate?.future;
    records[record.id] = record;
  }
}

class Device {
  Device(FakeCloud? cloud)
    : scope = AccountScope(const Account(id: _user)),
      store = InMemorySyncLocalStore() {
    sync = RepRankSyncService.attach(scope: scope, local: store, cloud: cloud);
  }

  final AccountScope scope;
  final InMemorySyncLocalStore store;
  late final RepRankSyncService sync;

  ExerciseEntry? entry(String id) {
    for (final record in store.all) {
      if (record.id == id) return record.entry;
    }
    return null;
  }
}

SyncRecord record(
  String id, {
  double weight = 135,
  int sets = 3,
  int reps = 8,
  required DateTime updatedAt,
  bool deleted = false,
  String session = 's1',
}) => SyncRecord(
  sessionDate: _day,
  entry: ExerciseEntry(
    id: id,
    userId: _user,
    sessionId: session,
    exerciseId: 'bench_press',
    weight: weight,
    sets: sets,
    reps: reps,
    createdAt: _t1,
    updatedAt: updatedAt,
    deleted: deleted,
  ),
);

void main() {
  late FakeCloud cloud;
  late Device phone;
  late Device tablet;

  setUp(() {
    cloud = FakeCloud();
    phone = Device(cloud);
    tablet = Device(cloud);
  });

  test('T-SYNC-01 ADR-02 the newer copy wins; ties keep the local copy', () {
    expect(remoteWins(localUpdatedAt: null, remoteUpdatedAt: _t1), isTrue);
    expect(remoteWins(localUpdatedAt: _t1, remoteUpdatedAt: _t2), isTrue);
    expect(remoteWins(localUpdatedAt: _t2, remoteUpdatedAt: _t1), isFalse);
    expect(remoteWins(localUpdatedAt: _t1, remoteUpdatedAt: _t1), isFalse);
  });

  test('T-SYNC-02 FR-09 UC-05 a workout saved on one device appears on '
      'another device signed in to the same account', () async {
    phone.store.saveLocal(record('e1', updatedAt: _t1));

    final pushed = await phone.sync.syncNow();
    final pulled = await tablet.sync.syncNow();

    expect(pushed.pushed, 1);
    expect(pulled.pulled, 1);
    expect(tablet.entry('e1')?.weight, 135);
    expect(tablet.entry('e1')?.sets, 3);
    expect(tablet.entry('e1')?.reps, 8);
    expect(phone.sync.status.state, SyncState.upToDate);
    expect(phone.sync.status.pending, 0);
  });

  test('T-SYNC-03 ADR-02 workouts added on different devices are all kept',
      () async {
    phone.store.saveLocal(record('e1', updatedAt: _t1));
    tablet.store.saveLocal(record('e2', updatedAt: _t2, session: 's2'));

    await phone.sync.syncNow();
    await tablet.sync.syncNow();
    await phone.sync.syncNow();

    expect(phone.store.all.map((r) => r.id), containsAll(['e1', 'e2']));
    expect(tablet.store.all.map((r) => r.id), containsAll(['e1', 'e2']));
    expect(cloud.records.keys, containsAll(['e1', 'e2']));
  });

  test('T-SYNC-04 ADR-02 R6 when both devices edit the same entry, the later '
      'edit is kept everywhere', () async {
    phone.store.saveLocal(record('e1', updatedAt: _t1));
    await phone.sync.syncNow();
    await tablet.sync.syncNow();

    // Phone edits first, tablet edits later; phone happens to sync first.
    phone.store.saveLocal(record('e1', weight: 140, updatedAt: _t2));
    tablet.store.saveLocal(record('e1', weight: 150, updatedAt: _t3));
    await phone.sync.syncNow();
    await tablet.sync.syncNow();
    await phone.sync.syncNow();

    expect(cloud.records['e1']?.entry.weight, 150);
    expect(phone.entry('e1')?.weight, 150);
    expect(tablet.entry('e1')?.weight, 150);
  });

  test('T-SYNC-05 R2 S-01 UC-05 A5 a save made offline is kept, the failure '
      'is reported, and the save uploads on the next sync', () async {
    cloud.offline = true;
    phone.store.saveLocal(record('e1', updatedAt: _t1));

    await expectLater(phone.sync.syncNow(), throwsA(isA<ServiceFailure>()));
    expect(phone.sync.status.state, SyncState.failed);
    expect(phone.sync.status.pending, 1);
    expect(phone.entry('e1'), isNotNull);

    cloud.offline = false;
    final retry = await phone.sync.syncNow();

    expect(retry.pushed, 1);
    expect(cloud.records, contains('e1'));
    expect(phone.sync.status.state, SyncState.upToDate);
    expect(phone.sync.status.pending, 0);
  });

  test('T-SYNC-06 ADR-02 an entry edited while it uploads stays pending, so '
      'the newer edit is not lost', () async {
    phone.store.saveLocal(record('e1', updatedAt: _t1));
    cloud.holdPushes();
    final running = phone.sync.syncNow();
    await pumpEventQueue();

    phone.store.saveLocal(record('e1', weight: 145, updatedAt: _t2));
    cloud.release();
    await running;

    final pending = await phone.store.pendingRecords();
    expect(pending.single.entry.weight, 145);
  });

  test('T-SYNC-07 ADR-02 a deleted entry is removed on the other device too',
      () async {
    phone.store.saveLocal(record('e1', updatedAt: _t1));
    await phone.sync.syncNow();
    await tablet.sync.syncNow();

    phone.store.saveLocal(record('e1', updatedAt: _t2, deleted: true));
    await phone.sync.syncNow();
    await tablet.sync.syncNow();

    expect(tablet.entry('e1')?.deleted, isTrue);
  });

  test('T-SYNC-08 CON-02 after sign-out, sync stops and writes nothing locally for '
      'the closed account', () async {
    phone.store.saveLocal(record('e1', updatedAt: _t1));
    cloud.holdPushes();
    final running = phone.sync.syncNow();
    await pumpEventQueue();

    final closing = phone.scope.close();
    cloud.release();
    await closing;
    await running;

    expect(await phone.store.pendingRecords(), hasLength(1));
    final after = await phone.sync.syncNow();
    expect(after.pushed, 0);
    expect(cloud.pushCount, 1);
  });

  test('T-SYNC-09 FR-09 two sync requests at once run one sync, not two',
      () async {
    phone.store.saveLocal(record('e1', updatedAt: _t1));

    final first = phone.sync.syncNow();
    final second = phone.sync.syncNow();
    await Future.wait([first, second]);

    expect(cloud.pushCount, 1);
  });

  test('T-SYNC-10 FR-09 with no cloud configured the app works on this '
      'device only and says so', () async {
    final offlineOnly = Device(null);
    offlineOnly.store.saveLocal(record('e1', updatedAt: _t1));

    final result = await offlineOnly.sync.syncNow();

    expect(result.pushed, 0);
    expect(offlineOnly.sync.status.state, SyncState.localOnly);
    expect(offlineOnly.sync.status.pending, 1);
  });
}
