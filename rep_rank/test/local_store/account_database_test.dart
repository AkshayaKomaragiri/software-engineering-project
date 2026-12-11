import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:sqflite/sqflite.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/workout/components/local_store/create_local_store.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('rep_rank_test_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('T-STORE-01 FR-02: workouts survive reopening', () async {
    final db = await initializeDatabase(
      userId: 'user-a',
      directoryPath: tempDir.path,
    );

    await db.insert('workout_sessions', {
      'session_id': 'session-1',
      'user_id': 'user-a',
      'start_time': '2026-12-06T10:00:00Z',
      'updated_at': '2026-12-06T10:00:00Z',
    });

    await db.insert('exercise_log', {
      'exercise_log_id': 'entry-1',
      'session_id': 'session-1',
      'exercise_id': 'bench_press',
      'created_at': '2026-12-06T10:00:00Z',
      'updated_at': '2026-12-06T10:00:00Z',
    });

    await closeLocalDatabase(db);

    final reopened = await initializeDatabase(
      userId: 'user-a',
      directoryPath: tempDir.path,
    );

    final rows = await reopened.query('exercise_log');

    expect(rows.length, 1);
    expect(rows.first['exercise_id'], 'bench_press');

    await closeLocalDatabase(reopened);
  });

  test('T-STORE-02 CON-02: accounts are isolated', () async {
    final first = await initializeDatabase(
      userId: 'user-a',
      directoryPath: tempDir.path,
    );

    final second = await initializeDatabase(
      userId: 'user-b',
      directoryPath: tempDir.path,
    );

    await first.insert('workout_sessions', {
      'session_id': 'session-1',
      'user_id': 'user-a',
      'start_time': '2026-12-06T10:00:00Z',
      'updated_at': '2026-12-06T10:00:00Z',
    });

    final firstRows = await first.query('workout_sessions');
    final secondRows = await second.query('workout_sessions');

    expect(firstRows.length, 1);
    expect(secondRows, isEmpty);

    await closeLocalDatabase(first);
    await closeLocalDatabase(second);
  });
}
