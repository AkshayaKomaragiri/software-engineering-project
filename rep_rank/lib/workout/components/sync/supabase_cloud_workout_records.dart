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

  @override
  Future<void> push(SyncRecord record) => _guard(() async {
    await _loadCatalog();
    final entry = record.entry;
    final exerciseUuid = _uuidBySlug![entry.exerciseId];
    if (exerciseUuid == null) {
      throw CloudUnavailable('Unknown exercise ${entry.exerciseId}.');
    }
    // Parent rows first: the session, then the exercise log, then its sets.
    await _client.from('workout_sessions').upsert({
      'session_id': entry.sessionId,
      'user_id': userId,
      'start_time': _iso(dateOnly(record.sessionDate)),
    }, onConflict: 'session_id', ignoreDuplicates: true);
    await _client.from('exercise_log').upsert({
      'exercise_log_id': entry.id,
      'session_id': entry.sessionId,
      'exercise_id': exerciseUuid,
      'created_at': _iso(entry.createdAt),
      'updated_at': _iso(entry.updatedAt),
      'deleted_at': entry.deleted ? _iso(entry.updatedAt) : null,
    }, onConflict: 'exercise_log_id');
    if (entry.deleted) return; // a deletion keeps the old sets as history
    await _client.from('set_log').delete().eq('exercise_log_id', entry.id);
    await _client.from('set_log').insert([
      for (var i = 0; i < entry.sets; i++)
        {
          'exercise_log_id': entry.id,
          'weight': entry.weight,
          'repetitions': entry.reps,
        },
    ]);
  });

  /// Turns one exercise_log row (with its session and sets) into a record.
  /// Returns null for rows the app cannot show: an exercise missing from the
  /// app's catalog, or a live entry whose sets never finished uploading.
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
