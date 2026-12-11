// Author: Anshika
//
// Workout Logging (P2 6.3): validates entries, records workouts and returns
// saved sessions and prior performance (UC-01, UC-02, FR-01, FR-02, FR-03).
//
// Every write goes to the local store first (ADR-02). The UI asks Sync to
// upload after a save, so this service never talks to the cloud itself.

import '../../domain/ids.dart';
import '../../domain/models.dart';
import '../exercise/exercise_catalog.dart';
import '../local_store/workout_store.dart';
import '../service_contracts.dart';
import '../sync/sync_record.dart';
import 'entry_validation.dart';

class RepRankWorkoutLoggingService extends WorkoutLoggingService {
  RepRankWorkoutLoggingService({
    required this.userId,
    required this._records,
    required this._catalog,
    DateTime Function()? clock,
    String Function()? newId,
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? newUuidV4;

  static const unknownExercise = 'Choose an exercise from the list.';
  static const deleteFailed = 'The entry was not deleted. Try again.';
  static const entryGone =
      'This entry is no longer in your history. Refresh and try again.';

  final String userId;
  final WorkoutRecords _records;
  final ExerciseCatalog _catalog;
  final DateTime Function() _clock;
  final String Function() _newId;

  /// Tells listeners the stored records changed outside this service, for
  /// example after Sync brought in workouts from another device.
  void recordsChanged() => notifyListeners();

  @override
  List<Exercise> findExercises(String text) => _catalog.search(text);

  @override
  Future<Session?> todaysWorkout() async {
    final today = dateOnly(_clock());
    for (final session in await _records.workoutHistory()) {
      if (dateOnly(session.sessionDate) == today) return session;
    }
    return null;
  }

  /// FR-03: the most recent live entry for the exercise, or null for
  /// UC-01 A2 ("No previous record").
  @override
  Future<PreviousPerformance?> previousPerformance(String exerciseId) async {
    final history = await _records.workoutHistory();
    return latestPerformance(history, exerciseId);
  }

  @override
  Future<Session> recordSession(List<SessionExercise> exercises) async {
    if (exercises.isEmpty) {
      throw const ServiceFailure('Add at least one exercise.');
    }
    if (exercises.any((item) => _catalog.byId(item.exercise.id) == null)) {
      throw const ServiceFailure(unknownExercise);
    }
    final now = _clock();
    final sessionId = _newId();
    final entries = [
      for (final (index, item) in exercises.indexed)
        _sessionEntry(
          item,
          sessionId,
          now.toUtc().add(Duration(microseconds: index)),
        ),
    ];
    final session = Session(
      id: sessionId,
      userId: userId,
      sessionDate: dateOnly(now),
      entries: entries,
    );
    await _records.saveSession(session);
    notifyListeners();
    return session;
  }

  ExerciseEntry _sessionEntry(
    SessionExercise item,
    String sessionId,
    DateTime timestamp,
  ) => ExerciseEntry(
    id: _newId(),
    userId: userId,
    sessionId: sessionId,
    exerciseId: item.exercise.id,
    setDetails: List.unmodifiable(item.sets),
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  /// UC-01 steps 7–8: validate, add to today's session (starting it if
  /// none exists) and store. A3 returns the bad fields; A4 a storage error.
  @override
  Future<EntrySaveResult> recordEntry(
    String exerciseId,
    EntryInput input,
  ) async {
    if (_catalog.byId(exerciseId) == null) {
      throw const ServiceFailure(unknownExercise);
    }
    final check = checkSets(input);
    final values = check.values;
    if (values == null) return InvalidEntry(check.errors);
    try {
      final today = dateOnly(_clock());
      final session = await todaysWorkout();
      final now = _clock().toUtc();
      final entry = ExerciseEntry(
        id: _newId(),
        userId: userId,
        sessionId: session?.id ?? _newId(),
        exerciseId: exerciseId,
        setDetails: values,
        createdAt: now,
        updatedAt: now,
      );
      await _records.save(SyncRecord(entry: entry, sessionDate: today));
      notifyListeners();
      return SavedEntry(entry);
    } on Exception {
      return const StorageFailed();
    }
  }

  /// Edits keep the entry's id and session and get a newer `updated_at`,
  /// so the edit wins over the older copy on other devices (ADR-02).
  @override
  Future<EntrySaveResult> updateEntry(
    ExerciseEntry entry,
    EntryInput input,
  ) async {
    final check = checkSets(input);
    final values = check.values;
    if (values == null) return InvalidEntry(check.errors);
    try {
      final sessionDate = await _sessionDateOf(entry);
      if (sessionDate == null) return const StorageFailed(entryGone);
      final updated = entry.copyWith(
        setDetails: values,
        updatedAt: _nextStamp(entry.updatedAt),
      );
      await _records.save(SyncRecord(entry: updated, sessionDate: sessionDate));
      notifyListeners();
      return SavedEntry(updated);
    } on Exception {
      return const StorageFailed();
    }
  }

  /// Soft delete: the entry stays stored with `deleted = true` so Sync can
  /// remove it on other devices too. It disappears from every read.
  @override
  Future<void> deleteEntry(ExerciseEntry entry) async {
    try {
      final sessionDate = await _sessionDateOf(entry);
      if (sessionDate == null) return; // Already gone: nothing to delete.
      final deleted = entry.copyWith(
        deleted: true,
        updatedAt: _nextStamp(entry.updatedAt),
      );
      await _records.save(SyncRecord(entry: deleted, sessionDate: sessionDate));
    } on Exception {
      throw const ServiceFailure(deleteFailed);
    }
    notifyListeners();
  }

  /// UC-02 step 2: past workouts, newest first.
  @override
  Future<List<Session>> history() => _records.workoutHistory();

  /// UC-02 step 4: one workout with its live entries.
  @override
  Future<Session?> workout(String sessionId) => _records.workoutById(sessionId);

  Future<DateTime?> _sessionDateOf(ExerciseEntry entry) async {
    final session = await _records.workoutById(entry.sessionId);
    return session == null ? null : dateOnly(session.sessionDate);
  }

  /// A change must be strictly newer than the copy it replaces, even if the
  /// clock has not moved, or last-write-wins could keep the old copy.
  DateTime _nextStamp(DateTime previous) {
    final now = _clock().toUtc();
    return now.isAfter(previous)
        ? now
        : previous.toUtc().add(const Duration(milliseconds: 1));
  }
}

/// FR-03 rule as a pure function: the newest live entry for [exerciseId].
/// [history] is newest session first; inside a session the latest entry
/// wins, so recording the same exercise twice today shows the second one.
PreviousPerformance? latestPerformance(
  List<Session> history,
  String exerciseId,
) {
  for (final session in history) {
    final matches = session.entries.where(
      (entry) => entry.exerciseId == exerciseId && !entry.deleted,
    );
    if (matches.isEmpty) continue;
    final latest = matches.reduce(
      (a, b) => b.createdAt.isAfter(a.createdAt) ? b : a,
    );
    return PreviousPerformance(
      date: dateOnly(session.sessionDate),
      entry: latest,
    );
  }
  return null;
}
