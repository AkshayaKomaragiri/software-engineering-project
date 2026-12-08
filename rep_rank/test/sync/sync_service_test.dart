// Author: Anshika
//
// Sync component tests (FR-09, ADR-02, UC-05, R2, R6). Each test name starts
// with its test ID and the requirement or decision its oracle comes from,
// so the names go straight into the P3 test inventory (§4.3).
//
// Two devices share one fake cloud. Each has a separate SQLite file and sync
// service in its own account scope.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/domain/models.dart' show Account;
import 'package:rep_rank/workout/components/local_store/create_local_store.dart';
import 'package:rep_rank/workout/components/sync/cloud_workout_records.dart';
import 'package:rep_rank/workout/components/sync/rep_rank_sync_service.dart';
import 'package:rep_rank/workout/components/sync/sqlite_sync_local_store.dart';
import 'package:rep_rank/workout/components/sync/sync_record.dart';
import 'package:rep_rank/workout/domain/models.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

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
  Completer<void>? _pushStarted;
  int pushCount = 0;

  void holdPushes() {
    _gate = Completer<void>();
    _pushStarted = Completer<void>();
  }

  Future<void> get pushStarted => _pushStarted!.future;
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
    _pushStarted?.complete();
    await _gate?.future;
    records[record.id] = record;
  }
}

class Device {
  Device._(this.directory, this.db, this.scope, this.store, this.sync);

  final Directory directory;
  final Database db;
  final AccountScope scope;
  final SqliteSyncLocalStore store;
  final RepRankSyncService sync;

  static Future<Device> create(FakeCloud? cloud) async {
    final directory = await Directory.systemTemp.createTemp(
      'rep_rank_sync_test_',
    );
    try {
      final db = await initializeDatabase(
        databasePath: path.join(directory.path, 'reprank.db'),
      );
      final scope = AccountScope(const Account(id: _user));
      final store = SqliteSyncLocalStore(db, userId: _user);
      final sync = RepRankSyncService.attach(
        scope: scope,
        local: store,
        cloud: cloud,
      );
      return Device._(directory, db, scope, store, sync);
    } on Object {
      await directory.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> saveLocal(SyncRecord record) async {
    final entry = record.entry;
    await db.transaction((txn) async {
      await txn.insert('workout_sessions', {
        'session_id': entry.sessionId,
        'user_id': _user,
        'start_time': record.sessionDate.toIso8601String(),
        'updated_at': entry.updatedAt.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('exercise_log', {
        'exercise_log_id': entry.id,
        'session_id': entry.sessionId,
        'exercise_id': entry.exerciseId,
        'created_at': entry.createdAt.toIso8601String(),
        'updated_at': entry.updatedAt.toIso8601String(),
        'deleted_at': entry.deleted ? entry.updatedAt.toIso8601String() : null,
        'is_pending': 1,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.delete(
        'set_log',
        where: 'exercise_log_id = ?',
        whereArgs: [entry.id],
      );
      for (var i = 0; i < entry.sets; i++) {
        await txn.insert('set_log', {
          'set_log_id': '${entry.id}_set_$i',
          'exercise_log_id': entry.id,
          'weight': entry.weight,
          'repetitions': entry.reps,
        });
      }
    });
  }

  Future<List<String>> get entryIds async => (await db.query(
    'exercise_log',
    columns: ['exercise_log_id'],
  )).map((row) => row['exercise_log_id']! as String).toList();

  Future<ExerciseEntry?> entry(String id) => store.entryById(id);

  Future<void> dispose() async {
    await scope.close();
    await db.close();
    await directory.delete(recursive: true);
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

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    cloud = FakeCloud();
    phone = await Device.create(cloud);
    tablet = await Device.create(cloud);
  });

  tearDown(() async {
    await phone.dispose();
    await tablet.dispose();
  });

  test('T-SYNC-01 ADR-02 the newer copy wins; ties keep the local copy', () {
    expect(remoteWins(localUpdatedAt: null, remoteUpdatedAt: _t1), isTrue);
    expect(remoteWins(localUpdatedAt: _t1, remoteUpdatedAt: _t2), isTrue);
    expect(remoteWins(localUpdatedAt: _t2, remoteUpdatedAt: _t1), isFalse);
    expect(remoteWins(localUpdatedAt: _t1, remoteUpdatedAt: _t1), isFalse);
  });

  test('T-SYNC-02 FR-09 UC-05 a workout saved on one device appears on '
      'another device signed in to the same account', () async {
    await phone.saveLocal(record('e1', updatedAt: _t1));

    final pushed = await phone.sync.syncNow();
    final pulled = await tablet.sync.syncNow();

    expect(pushed.pushed, 1);
    expect(pulled.pulled, 1);
    expect((await tablet.entry('e1'))?.weight, 135);
    expect((await tablet.entry('e1'))?.sets, 3);
    expect((await tablet.entry('e1'))?.reps, 8);
    expect(phone.sync.status.state, SyncState.upToDate);
    expect(phone.sync.status.pending, 0);
  });

  test(
    'T-SYNC-03 ADR-02 workouts added on different devices are all kept',
    () async {
      await phone.saveLocal(record('e1', updatedAt: _t1));
      await tablet.saveLocal(record('e2', updatedAt: _t2, session: 's2'));

      await phone.sync.syncNow();
      await tablet.sync.syncNow();
      await phone.sync.syncNow();

      expect(await phone.entryIds, containsAll(['e1', 'e2']));
      expect(await tablet.entryIds, containsAll(['e1', 'e2']));
      expect(cloud.records.keys, containsAll(['e1', 'e2']));
    },
  );

  test('T-SYNC-04 ADR-02 R6 when both devices edit the same entry, the later '
      'edit is kept everywhere', () async {
    await phone.saveLocal(record('e1', updatedAt: _t1));
    await phone.sync.syncNow();
    await tablet.sync.syncNow();

    // Phone edits first, tablet edits later; phone happens to sync first.
    await phone.saveLocal(record('e1', weight: 140, updatedAt: _t2));
    await tablet.saveLocal(record('e1', weight: 150, updatedAt: _t3));
    await phone.sync.syncNow();
    await tablet.sync.syncNow();
    await phone.sync.syncNow();

    expect(cloud.records['e1']?.entry.weight, 150);
    expect((await phone.entry('e1'))?.weight, 150);
    expect((await tablet.entry('e1'))?.weight, 150);
  });

  test('T-SYNC-05 R2 S-01 UC-05 A5 a save made offline is kept, the failure '
      'is reported, and the save uploads on the next sync', () async {
    cloud.offline = true;
    await phone.saveLocal(record('e1', updatedAt: _t1));

    await expectLater(phone.sync.syncNow(), throwsA(isA<ServiceFailure>()));
    expect(phone.sync.status.state, SyncState.failed);
    expect(phone.sync.status.pending, 1);
    expect(await phone.entry('e1'), isNotNull);

    cloud.offline = false;
    final retry = await phone.sync.syncNow();

    expect(retry.pushed, 1);
    expect(cloud.records, contains('e1'));
    expect(phone.sync.status.state, SyncState.upToDate);
    expect(phone.sync.status.pending, 0);
  });

  test('T-SYNC-06 ADR-02 an entry edited while it uploads stays pending, so '
      'the newer edit is not lost', () async {
    await phone.saveLocal(record('e1', updatedAt: _t1));
    cloud.holdPushes();
    final running = phone.sync.syncNow();
    await cloud.pushStarted;

    await phone.saveLocal(record('e1', weight: 145, updatedAt: _t2));
    cloud.release();
    await running;

    final pending = await phone.store.pendingRecords();
    expect(pending.single.entry.weight, 145);
  });

  test('T-SYNC-06a account-scoped store operations cannot access another '
      'account entry', () async {
    await phone.db.insert('workout_sessions', {
      'session_id': 'foreign-session',
      'user_id': 'user-b',
      'start_time': _day.toIso8601String(),
      'updated_at': _t1.toIso8601String(),
    });
    await phone.db.insert('exercise_log', {
      'exercise_log_id': 'foreign-entry',
      'session_id': 'foreign-session',
      'exercise_id': 'bench_press',
      'created_at': _t1.toIso8601String(),
      'updated_at': _t1.toIso8601String(),
      'is_pending': 1,
    });

    expect(await phone.entry('foreign-entry'), isNull);
    await phone.store.markSynced(record('foreign-entry', updatedAt: _t2));
    expect(
      (await phone.db.query(
        'exercise_log',
        columns: ['is_pending'],
        where: 'exercise_log_id = ?',
        whereArgs: ['foreign-entry'],
      )).single['is_pending'],
      1,
    );
    await expectLater(
      phone.store.applyRemote(record('foreign-entry', updatedAt: _t2)),
      throwsA(isA<StateError>()),
    );
    expect(
      (await phone.db.query(
        'exercise_log',
        columns: ['session_id'],
        where: 'exercise_log_id = ?',
        whereArgs: ['foreign-entry'],
      )).single['session_id'],
      'foreign-session',
    );
  });

  test(
    'T-SYNC-06b applyRemote does not replace a newer stored version',
    () async {
      await phone.saveLocal(record('e1', weight: 150, updatedAt: _t3));

      final applied = await phone.store.applyRemote(
        record('e1', weight: 140, updatedAt: _t2),
      );

      expect(applied, isFalse);
      expect((await phone.entry('e1'))?.weight, 150);
      expect((await phone.store.pendingRecords()).single.entry.updatedAt, _t3);
    },
  );

  test('T-SYNC-06c an edit with the same timestamp as the uploaded version '
      'stays pending', () async {
    await phone.saveLocal(record('e1', updatedAt: _t1));
    cloud.holdPushes();
    final running = phone.sync.syncNow();
    await cloud.pushStarted;

    await phone.saveLocal(record('e1', weight: 145, updatedAt: _t1));
    cloud.release();
    await running;

    final pending = await phone.store.pendingRecords();
    expect(pending.single.entry.weight, 145);
  });

  test(
    'T-SYNC-07 ADR-02 a deleted entry is removed on the other device too',
    () async {
      await phone.saveLocal(record('e1', updatedAt: _t1));
      await phone.sync.syncNow();
      await tablet.sync.syncNow();

      await phone.saveLocal(record('e1', updatedAt: _t2, deleted: true));
      await phone.sync.syncNow();
      await tablet.sync.syncNow();

      expect((await tablet.entry('e1'))?.deleted, isTrue);
    },
  );

  test('T-SYNC-08 CON-02 after sign-out, sync stops and writes nothing locally for '
      'the closed account', () async {
    await phone.saveLocal(record('e1', updatedAt: _t1));
    cloud.holdPushes();
    final running = phone.sync.syncNow();
    await cloud.pushStarted;

    final closing = phone.scope.close();
    cloud.release();
    await closing;
    await running;

    expect(await phone.store.pendingRecords(), hasLength(1));
    final after = await phone.sync.syncNow();
    expect(after.pushed, 0);
    expect(cloud.pushCount, 1);
  });

  test(
    'T-SYNC-09 FR-09 two sync requests at once run one sync, not two',
    () async {
      await phone.saveLocal(record('e1', updatedAt: _t1));

      final first = phone.sync.syncNow();
      final second = phone.sync.syncNow();
      await Future.wait([first, second]);

      expect(cloud.pushCount, 1);
    },
  );

  test('T-SYNC-10 FR-09 with no cloud configured the app works on this '
      'device only and says so', () async {
    final offlineOnly = await Device.create(null);
    try {
      await offlineOnly.saveLocal(record('e1', updatedAt: _t1));

      final result = await offlineOnly.sync.syncNow();

      expect(result.pushed, 0);
      expect(offlineOnly.sync.status.state, SyncState.localOnly);
      expect(offlineOnly.sync.status.pending, 1);
    } finally {
      await offlineOnly.dispose();
    }
  });
}
