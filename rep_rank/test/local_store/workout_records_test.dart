import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:rep_rank/workout/domain/models.dart';
import 'package:rep_rank/workout/components/local_store/create_local_store.dart';
import 'package:rep_rank/workout/components/local_store/workout_records.dart';
import 'package:rep_rank/workout/components/sync/sqlite_sync_local_store.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late SqliteWorkoutRecords store;

  Session session({String id = 'session-1', DateTime? date}) => Session(
    id: id,
    userId: 'user-a',
    sessionDate: date ?? DateTime(2026, 12, 6),
    entries: [],
  );

  ExerciseEntry entry({
    String id = 'entry-1',
    String sessionId = 'session-1',
  }) => ExerciseEntry(
    id: id,
    userId: 'user-a',
    sessionId: sessionId,
    exerciseId: 'bench_press',
    weight: 185,
    sets: 3,
    reps: 5,
    createdAt: DateTime.utc(2026, 12, 6, 10),
    updatedAt: DateTime.utc(2026, 12, 6, 10),
  );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('rep_rank_crud_');
    db = await initializeDatabase(
      userId: 'user-a',
      directoryPath: tempDir.path,
    );
    store = SqliteWorkoutRecords(db, userId: 'user-a');
  });

  tearDown(() async {
    await closeLocalDatabase(db);
    await tempDir.delete(recursive: true);
  });

  test('T-STORE-03 FR-02: save and retrieve workout history', () async {
    await store.save(session(), entry());

    final history = await store.workoutHistory();

    expect(history, hasLength(1));
    expect(history.first.entries, hasLength(1));
    expect(history.first.entries.first.weight, 185);
    expect(history.first.entries.first.sets, 3);
    expect(history.first.entries.first.reps, 5);

    final found = await store.workoutById('session-1');
    expect(found?.id, 'session-1');
  });

  test('T-STORE-04 UC-02: updating a workout persists new values', () async {
    final original = entry();
    await store.save(session(), original);

    final updated = original.copyWith(
      weight: 200,
      sets: 2,
      reps: 6,
      updatedAt: DateTime.utc(2026, 12, 6, 11),
    );
    await store.save(session(), updated);

    final entries = await store.entriesForExercise('bench_press');

    expect(entries, hasLength(1));
    expect(entries.first.weight, 200);
    expect(entries.first.sets, 2);
    expect(entries.first.reps, 6);
  });

  test('T-STORE-05 UC-02: soft deletion hides workout history', () async {
    final original = entry();
    await store.save(session(), original);

    final deleted = original.copyWith(
      deleted: true,
      updatedAt: DateTime.utc(2026, 12, 6, 12),
    );
    await store.save(session(), deleted);

    expect(await store.workoutHistory(), isEmpty);
    expect(await store.entriesForExercise('bench_press'), isEmpty);

    final rows = await db.query('exercise_log');
    expect(rows, hasLength(1));
    expect(rows.first['deleted_at'], isNotNull);
  });

  test('T-STORE-06 FR-05: workout count uses distinct dates', () async {
    await store.save(session(), entry());
    await store.save(session(), entry(id: 'entry-2'));

    expect(
      await store.countWorkoutsBetween(
        DateTime(2026, 12, 6),
        DateTime(2026, 12, 6),
      ),
      1,
    );

    await store.save(
      session(id: 'session-2', date: DateTime(2026, 12, 7)),
      entry(id: 'entry-3', sessionId: 'session-2'),
    );

    expect(
      await store.countWorkoutsBetween(
        DateTime(2026, 12, 6),
        DateTime(2026, 12, 7),
      ),
      2,
    );
  });

  test('T-STORE-07 FR-05: settings persist in SQLite', () async {
    await store.writeSetting('weekly_goal', '4');
    expect(await store.readSetting('weekly_goal'), '4');

    await store.writeSetting('weekly_goal', '5');
    expect(await store.readSetting('weekly_goal'), '5');
  });

  test('T-STORE-08 ADR-02: newer edit remains pending', () async {
    final original = entry();
    await store.save(session(), original);

    final sync = SqliteSyncLocalStore(db, userId: 'user-a');
    final uploaded = (await sync.pendingRecords()).single;

    final newer = original.copyWith(
      weight: 200,
      updatedAt: DateTime.utc(2026, 12, 6, 11),
    );
    await store.save(session(), newer);

    await sync.markSynced(uploaded);
    expect(await sync.pendingRecords(), hasLength(1));

    await sync.markSynced((await sync.pendingRecords()).single);
    expect(await sync.pendingRecords(), isEmpty);
  });
}
