import 'package:sqflite/sqflite.dart';

import '../../domain/models.dart';

List<WorkoutSet> decodeWorkoutSets(Iterable<Map<String, Object?>> rows) =>
    List.unmodifiable(
      rows.map(
        (row) => (
          weight: (row['weight'] as num).toDouble(),
          reps: (row['repetitions'] as num).toInt(),
        ),
      ),
    );

abstract interface class WorkoutRecords {
  Future<void> save(Session session, ExerciseEntry entry);
  Future<List<Session>> workoutHistory();
  Future<Session?> workoutById(String id);
  Future<Session?> latestSessionOn(DateTime date);
  Future<List<ExerciseEntry>> entriesForExercise(String exerciseId);
  Future<List<String>> loggedExerciseIds();
  Future<int> countWorkoutsBetween(DateTime start, DateTime end);
  Future<String?> readSetting(String key);
  Future<void> writeSetting(String key, String? value);
}

class SqliteWorkoutRecords implements WorkoutRecords {
  SqliteWorkoutRecords(this._db, {required this.userId});

  final Database _db;
  final String userId;

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _validateEntry(ExerciseEntry entry) {
    if (!entry.deleted &&
        (entry.sets < 1 ||
            entry.sets > 50 ||
            entry.setDetails.any(
              (set) =>
                  !set.weight.isFinite ||
                  set.weight <= 0 ||
                  set.weight > 2000 ||
                  set.reps < 1 ||
                  set.reps > 100,
            ))) {
      throw ArgumentError('Invalid workout weight, sets, or reps');
    }
  }

  @override
  Future<void> save(Session session, ExerciseEntry entry) =>
      _saveEntries(session, [entry]);

  Future<void> saveSession(Session session) =>
      _saveEntries(session, session.entries);

  Future<void> _saveEntries(
    Session session,
    List<ExerciseEntry> entries,
  ) async {
    if (session.userId != userId || entries.isEmpty) {
      throw StateError('Expected a workout session for this account');
    }
    for (final entry in entries) {
      if (entry.userId != userId || entry.sessionId != session.id) {
        throw StateError('Exercise belongs to a different account or session');
      }
      _validateEntry(entry);
    }
    await _db.transaction((txn) async {
      final sessionData = {
        'user_id': userId,
        'start_time': session.sessionDate.toIso8601String(),
        'updated_at': entries.last.updatedAt.toUtc().toIso8601String(),
      };

      final sessionCount = await txn.update(
        'workout_sessions',
        sessionData,
        where: 'session_id = ? AND user_id = ?',
        whereArgs: [session.id, userId],
      );

      if (sessionCount == 0) {
        await txn.insert('workout_sessions', {
          'session_id': session.id,
          ...sessionData,
        });
      }

      for (final entry in entries) {
        await _saveEntry(txn, entry);
      }
    });
  }

  Future<void> _saveEntry(Transaction txn, ExerciseEntry entry) async {
    final entryData = {
      'session_id': entry.sessionId,
      'exercise_id': entry.exerciseId,
      'created_at': entry.createdAt.toUtc().toIso8601String(),
      'updated_at': entry.updatedAt.toUtc().toIso8601String(),
      'deleted_at': entry.deleted
          ? entry.updatedAt.toUtc().toIso8601String()
          : null,
      'is_pending': 1,
    };

    final entryCount = await txn.update(
      'exercise_log',
      entryData,
      where: 'exercise_log_id = ?',
      whereArgs: [entry.id],
    );

    if (entryCount == 0) {
      await txn.insert('exercise_log', {
        'exercise_log_id': entry.id,
        ...entryData,
      });
    }

    if (!entry.deleted) {
      await txn.delete(
        'set_log',
        where: 'exercise_log_id = ?',
        whereArgs: [entry.id],
      );

      for (final (i, set) in entry.setDetails.indexed) {
        await txn.insert('set_log', {
          'set_log_id': '${entry.id}_set_$i',
          'exercise_log_id': entry.id,
          'weight': set.weight,
          'repetitions': set.reps,
        });
      }
    }
  }

  Future<ExerciseEntry> _decodeEntry(Map<String, Object?> row) async {
    final sets = await _db.query(
      'set_log',
      where: 'exercise_log_id = ? AND deleted_at IS NULL',
      whereArgs: [row['exercise_log_id']],
      orderBy: 'rowid ASC',
    );

    return ExerciseEntry(
      id: row['exercise_log_id'] as String,
      userId: userId,
      sessionId: row['session_id'] as String,
      exerciseId: row['exercise_id'] as String,
      setDetails: decodeWorkoutSets(sets),
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
      deleted: row['deleted_at'] != null,
    );
  }

  Future<List<ExerciseEntry>> _sessionEntries(String sessionId) async {
    final rows = await _db.query(
      'exercise_log',
      where: 'session_id = ? AND deleted_at IS NULL',
      whereArgs: [sessionId],
      orderBy: 'created_at ASC',
    );

    final entries = <ExerciseEntry>[];
    for (final row in rows) {
      entries.add(await _decodeEntry(row));
    }
    return entries;
  }

  Future<Session> _decodeSession(Map<String, Object?> row) async {
    final id = row['session_id'] as String;
    return Session(
      id: id,
      userId: userId,
      sessionDate: DateTime.parse(row['start_time'] as String),
      entries: await _sessionEntries(id),
    );
  }

  @override
  Future<List<Session>> workoutHistory() async {
    final rows = await _db.query(
      'workout_sessions',
      where: 'user_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      orderBy: 'start_time DESC',
    );

    final history = <Session>[];
    for (final row in rows) {
      final session = await _decodeSession(row);
      if (session.entries.isNotEmpty) history.add(session);
    }
    history.sort((a, b) {
      final byDate = b.sessionDate.compareTo(a.sessionDate);
      return byDate == 0
          ? b.entries.last.createdAt.compareTo(a.entries.last.createdAt)
          : byDate;
    });
    return history;
  }

  @override
  Future<Session?> workoutById(String id) async {
    final rows = await _db.query(
      'workout_sessions',
      where: 'session_id = ? AND user_id = ? AND deleted_at IS NULL',
      whereArgs: [id, userId],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    final session = await _decodeSession(rows.first);
    return session.entries.isEmpty ? null : session;
  }

  @override
  Future<Session?> latestSessionOn(DateTime date) async {
    final rows = await _db.query(
      'workout_sessions',
      where: 'user_id = ? AND start_time LIKE ? AND deleted_at IS NULL',
      whereArgs: [userId, '${_dateKey(date)}%'],
      orderBy: 'start_time DESC',
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return _decodeSession(rows.first);
  }

  @override
  Future<List<ExerciseEntry>> entriesForExercise(String exerciseId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT e.* FROM exercise_log e
      JOIN workout_sessions s ON s.session_id = e.session_id
      WHERE s.user_id = ?
        AND s.deleted_at IS NULL
        AND e.exercise_id = ?
        AND e.deleted_at IS NULL
      ORDER BY e.updated_at DESC
    ''',
      [userId, exerciseId],
    );

    final entries = <ExerciseEntry>[];
    for (final row in rows) {
      entries.add(await _decodeEntry(row));
    }
    return entries;
  }

  @override
  Future<List<String>> loggedExerciseIds() async {
    final rows = await _db.rawQuery(
      '''
      SELECT DISTINCT e.exercise_id FROM exercise_log e
      JOIN workout_sessions s ON s.session_id = e.session_id
      WHERE s.user_id = ?
        AND s.deleted_at IS NULL
        AND e.deleted_at IS NULL
      ORDER BY e.exercise_id
    ''',
      [userId],
    );

    return rows.map((row) => row['exercise_id'] as String).toList();
  }

  @override
  Future<int> countWorkoutsBetween(DateTime start, DateTime end) async {
    final rows = await _db.rawQuery(
      '''
      SELECT COUNT(DISTINCT SUBSTR(s.start_time, 1, 10)) AS total
      FROM workout_sessions s
      JOIN exercise_log e ON e.session_id = s.session_id
      WHERE s.user_id = ?
        AND s.deleted_at IS NULL
        AND e.deleted_at IS NULL
        AND SUBSTR(s.start_time, 1, 10) BETWEEN ? AND ?
    ''',
      [userId, _dateKey(start), _dateKey(end)],
    );

    return (rows.first['total'] as num).toInt();
  }

  @override
  Future<String?> readSetting(String key) async {
    final rows = await _db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );

    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  @override
  Future<void> writeSetting(String key, String? value) async {
    if (value == null) {
      await _db.delete('settings', where: 'key = ?', whereArgs: [key]);
      return;
    }
    await _db.transaction((txn) async {
      final count = await txn.update(
        'settings',
        {'value': value},
        where: 'key = ?',
        whereArgs: [key],
      );

      if (count == 0) {
        await txn.insert('settings', {'key': key, 'value': value});
      }
    });
  }
}
