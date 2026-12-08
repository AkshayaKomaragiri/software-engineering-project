import 'package:sqflite/sqflite.dart';

import '../../domain/models.dart';
import './sync_record.dart';
import './sync_local_store.dart';

class SqliteSyncLocalStore implements SyncLocalStore {
  SqliteSyncLocalStore(this._db, {required this.userId});

  final Database _db;
  final String userId;

  @override
  Future<List<SyncRecord>> pendingRecords() async {
    final logRows = await _db.rawQuery(
      '''
      SELECT l.*, s.start_time, s.user_id 
      FROM exercise_log l
      JOIN workout_sessions s ON l.session_id = s.session_id
      WHERE s.user_id = ? AND l.is_pending = 1
    ''',
      [userId],
    );

    final records = <SyncRecord>[];
    for (final logRow in logRows) {
      final logId = logRow['exercise_log_id'] as String;

      final setRows = await _db.query(
        'set_log',
        where: 'exercise_log_id = ? AND deleted_at IS NULL',
        whereArgs: [logId],
      );

      final firstSet = setRows.isNotEmpty ? setRows.first : null;

      records.add(
        SyncRecord(
          sessionDate: _dateOnly(
            DateTime.parse(logRow['start_time'] as String),
          ),
          entry: ExerciseEntry(
            id: logId,
            userId: userId,
            sessionId: logRow['session_id'] as String,
            exerciseId: logRow['exercise_id'] as String, // catalog slug
            weight: (firstSet?['weight'] as num? ?? 0).toDouble(),
            sets: setRows.length,
            reps: (firstSet?['repetitions'] as num? ?? 0).toInt(),
            createdAt: DateTime.parse(logRow['created_at'] as String),
            updatedAt: DateTime.parse(logRow['updated_at'] as String),
            deleted: logRow['deleted_at'] != null,
          ),
        ),
      );
    }
    return records;
  }

  @override
  Future<ExerciseEntry?> entryById(String entryId) async {
    final maps = await _db.rawQuery(
      '''
      SELECT l.*
      FROM exercise_log l
      JOIN workout_sessions s ON l.session_id = s.session_id
      WHERE l.exercise_log_id = ? AND s.user_id = ?
      ''',
      [entryId, userId],
    );
    if (maps.isEmpty) return null;
    final row = maps.first;

    final setRows = await _db.query(
      'set_log',
      where: 'exercise_log_id = ?',
      whereArgs: [entryId],
    );

    final firstSet = setRows.isNotEmpty ? setRows.first : null;

    return ExerciseEntry(
      id: row['exercise_log_id'] as String,
      userId: userId,
      sessionId: row['session_id'] as String,
      exerciseId: row['exercise_id'] as String,
      weight: (firstSet?['weight'] as num? ?? 0).toDouble(),
      sets: setRows.length,
      reps: (firstSet?['repetitions'] as num? ?? 0).toInt(),
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
      deleted: row['deleted_at'] != null,
    );
  }

  @override
  Future<bool> applyRemote(SyncRecord record) async {
    final entry = record.entry;
    if (entry.userId != userId) {
      throw StateError('Cannot apply a record belonging to another account.');
    }

    return _db.transaction((txn) async {
      final sessionRows = await txn.query(
        'workout_sessions',
        columns: ['user_id'],
        where: 'session_id = ?',
        whereArgs: [entry.sessionId],
      );
      if (sessionRows.isNotEmpty && sessionRows.first['user_id'] != userId) {
        throw StateError('Cannot apply a record to another account session.');
      }

      final existingRows = await txn.rawQuery(
        '''
        SELECT l.updated_at, s.user_id
        FROM exercise_log l
        LEFT JOIN workout_sessions s ON l.session_id = s.session_id
        WHERE l.exercise_log_id = ?
        ''',
        [entry.id],
      );
      if (existingRows.isNotEmpty) {
        final existing = existingRows.first;
        if (existing['user_id'] != userId) {
          throw StateError(
            'Cannot replace a record belonging to another account.',
          );
        }
        final storedUpdatedAt = DateTime.parse(
          existing['updated_at'] as String,
        );
        if (!entry.updatedAt.isAfter(storedUpdatedAt)) return false;
      }

      // 1. Ensure workout session exists locally
      await txn.insert('workout_sessions', {
        'session_id': entry.sessionId,
        'user_id': userId,
        'start_time': record.sessionDate.toIso8601String(),
        'updated_at': entry.updatedAt.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      // 2. Insert or update exercise log (marked as synced: is_pending = 0)
      await txn.insert('exercise_log', {
        'exercise_log_id': entry.id,
        'session_id': entry.sessionId,
        'exercise_id': entry.exerciseId,
        'created_at': entry.createdAt.toIso8601String(),
        'updated_at': entry.updatedAt.toIso8601String(),
        'deleted_at': entry.deleted ? entry.updatedAt.toIso8601String() : null,
        'is_pending': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      // 3. Replace set logs for this entry
      await txn.delete(
        'set_log',
        where: 'exercise_log_id = ?',
        whereArgs: [entry.id],
      );

      if (!entry.deleted) {
        for (int i = 0; i < entry.sets; i++) {
          await txn.insert('set_log', {
            'set_log_id': '${entry.id}_set_$i', // Generate unique local ID
            'exercise_log_id': entry.id,
            'weight': entry.weight,
            'repetitions': entry.reps,
          });
        }
      }
      return true;
    });
  }

  @override
  Future<void> markSynced(SyncRecord uploadedRecord) async {
    await _db.transaction((txn) async {
      final rows = await txn.rawQuery(
        '''
        SELECT l.*, s.start_time
        FROM exercise_log l
        JOIN workout_sessions s ON l.session_id = s.session_id
        WHERE l.exercise_log_id = ? AND s.user_id = ? AND l.is_pending = 1
        ''',
        [uploadedRecord.id, userId],
      );
      if (rows.isEmpty) return;

      final row = rows.first;
      final setRows = await txn.query(
        'set_log',
        where: 'exercise_log_id = ? AND deleted_at IS NULL',
        whereArgs: [uploadedRecord.id],
      );
      final firstSet = setRows.isNotEmpty ? setRows.first : null;
      final currentRecord = SyncRecord(
        sessionDate: _dateOnly(DateTime.parse(row['start_time'] as String)),
        entry: ExerciseEntry(
          id: row['exercise_log_id'] as String,
          userId: userId,
          sessionId: row['session_id'] as String,
          exerciseId: row['exercise_id'] as String,
          weight: (firstSet?['weight'] as num? ?? 0).toDouble(),
          sets: setRows.length,
          reps: (firstSet?['repetitions'] as num? ?? 0).toInt(),
          createdAt: DateTime.parse(row['created_at'] as String),
          updatedAt: DateTime.parse(row['updated_at'] as String),
          deleted: row['deleted_at'] != null,
        ),
      );
      if (!sameSyncRecordSnapshot(currentRecord, uploadedRecord)) return;

      await txn.update(
        'exercise_log',
        {'is_pending': 0},
        where: '''
          exercise_log_id = ? AND is_pending = 1
          AND session_id IN (
            SELECT session_id FROM workout_sessions WHERE user_id = ?
          )
        ''',
        whereArgs: [uploadedRecord.id, userId],
      );
    });
  }

  DateTime _dateOnly(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }
}
