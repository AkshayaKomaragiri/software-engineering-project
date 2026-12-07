// Author: Anshika
//
// Cloud Workout Records on Supabase (ADR-03). Maps one app entry onto the
// team's cloud tables (Laxmi's schema):
//
//   app ExerciseEntry          cloud
//   -----------------          -----
//   sessionId + sessionDate -> workout_sessions (session_id, start_time)
//   id, exerciseId, times   -> exercise_log (exercise_log_id, exercise_id,
//                                            updated_at, deleted_at)
//   weight, sets, reps      -> set_log: one row per set, each with the same
//                                       weight and repetitions (decision T-1)
//
// The app's exercise ids are catalog slugs ("bench_press"); the cloud uses
// UUIDs. The exercises.slug column (migration 20261203120000) links them.
// Uploads go through one database function so they are atomic (see push).
// Row-level security limits every query to the signed-in user (CON-02).

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models.dart';
import 'cloud_workout_records.dart';
import 'sync_record.dart';

class SupabaseCloudWorkoutRecords implements CloudWorkoutRecords {
  SupabaseCloudWorkoutRecords(this._client, {required this.userId});

  final SupabaseClient _client;

  /// The signed-in account; must match the session the client holds.
  final String userId;

  Map<String, String>? _uuidBySlug;
  Map<String, String>? _slugByUuid;

  static const _logColumns =
      'exercise_log_id, session_id, exercise_id, created_at, updated_at, '
      'deleted_at, workout_sessions!inner(start_time, user_id), '
      'set_log(weight, repetitions, deleted_at)';

  @override
  Future<List<SyncRecord>> fetchAll() => _guard(() async {
    await _loadCatalog();
    final rows = await _client
        .from('exercise_log')
        .select(_logColumns)
        .eq('workout_sessions.user_id', userId);
    final records = <SyncRecord>[];
    for (final row in rows) {
      final record = _toRecord(row);
      if (record != null) records.add(record);
    }
    return records;
  });

  /// Uploads one entry with a single call to the `sync_exercise_entry`
  /// database function (migration 20261203180000). Postgres runs it as one
  /// transaction, so the session, the exercise log and its sets change
  /// together or not at all. Sending the same version again changes nothing,
  /// so a retry after a lost reply is safe.
  @override
  Future<void> push(SyncRecord record) => _guard(() async {
    final entry = record.entry;
    await _client.rpc(
      'sync_exercise_entry',
      params: {
        'p_session_id': entry.sessionId,
        'p_session_start': _iso(dateOnly(record.sessionDate)),
        'p_entry_id': entry.id,
        'p_exercise_slug': entry.exerciseId,
        'p_created_at': _iso(entry.createdAt),
        'p_updated_at': _iso(entry.updatedAt),
        'p_deleted': entry.deleted,
        'p_weight': entry.weight,
        'p_sets': entry.sets,
        'p_reps': entry.reps,
      },
    );
  });

  /// Turns one exercise_log row (with its session and sets) into a record.
  /// Returns null for rows the app cannot show: an exercise missing from the
  /// app's catalog, or a live entry with no sets (only possible for data
  /// written outside the app, since uploads are atomic).
  SyncRecord? _toRecord(Map<String, dynamic> row) {
    final slug = _slugByUuid![row['exercise_id']];
    if (slug == null) return null;
    final session = row['workout_sessions'] as Map<String, dynamic>;
    final sets = (row['set_log'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .where((setRow) => setRow['deleted_at'] == null)
        .toList();
    final deleted = row['deleted_at'] != null;
    if (!deleted && sets.isEmpty) return null;
    final first = sets.isEmpty ? null : sets.first;
    final updatedAt = DateTime.parse(row['updated_at'] as String);
    return SyncRecord(
      sessionDate: dateOnly(DateTime.parse(session['start_time'] as String)),
      entry: ExerciseEntry(
        id: row['exercise_log_id'] as String,
        userId: userId,
        sessionId: row['session_id'] as String,
        exerciseId: slug,
        weight: (first?['weight'] as num? ?? 0).toDouble(),
        sets: sets.length,
        reps: (first?['repetitions'] as num? ?? 0).toInt(),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: updatedAt,
        deleted: deleted,
      ),
    );
  }

  /// Loads the slug <-> UUID map once per sign-in.
  Future<void> _loadCatalog() async {
    if (_uuidBySlug != null) return;
    final rows = await _client.from('exercises').select('exercise_id, slug');
    final bySlug = <String, String>{};
    for (final row in rows) {
      final slug = row['slug'] as String?;
      if (slug != null) bySlug[slug] = row['exercise_id'] as String;
    }
    _uuidBySlug = bySlug;
    _slugByUuid = {for (final e in bySlug.entries) e.value: e.key};
  }

  /// Any network, auth or database error becomes [CloudUnavailable], so the
  /// sync service treats every cloud failure the same way.
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on CloudUnavailable {
      rethrow;
    } on Object catch (error) {
      throw CloudUnavailable(error.toString());
    }
  }

  static String _iso(DateTime value) => value.toUtc().toIso8601String();
}
