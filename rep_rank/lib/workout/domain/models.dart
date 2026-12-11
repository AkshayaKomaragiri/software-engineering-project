class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.category,
    required this.equipment,
    this.aliases = const [],
  });

  final String id;
  final String name;
  final String category;
  final String equipment;
  final List<String> aliases;
}

double estimateOneRepMax(double weight, int reps) => weight * (1 + reps / 30);

class ExerciseEntry {
  const ExerciseEntry({
    required this.id,
    required this.userId,
    required this.sessionId,
    required this.exerciseId,
    required this.weight,
    required this.sets,
    required this.reps,
    required this.createdAt,
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final String userId;
  final String sessionId;
  final String exerciseId;
  final double weight;
  final int sets;
  final int reps;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool deleted;

  double get estimatedOneRepMax => estimateOneRepMax(weight, reps);

  ExerciseEntry copyWith({
    double? weight,
    int? sets,
    int? reps,
    DateTime? updatedAt,
    bool? deleted,
  }) => ExerciseEntry(
    id: id,
    userId: userId,
    sessionId: sessionId,
    exerciseId: exerciseId,
    weight: weight ?? this.weight,
    sets: sets ?? this.sets,
    reps: reps ?? this.reps,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
  );
}

class Session {
  Session({
    required this.id,
    required this.userId,
    required this.sessionDate,
    required List<ExerciseEntry> entries,
  }) : entries = List.unmodifiable(entries);

  final String id;
  final String userId;
  final DateTime sessionDate;
  final List<ExerciseEntry> entries;
}

class EntryInput {
  const EntryInput({
    required this.weight,
    required this.sets,
    required this.reps,
  });

  final String weight;
  final String sets;
  final String reps;
}

sealed class EntrySaveResult {
  const EntrySaveResult();
}

class SavedEntry extends EntrySaveResult {
  const SavedEntry(this.entry);
  final ExerciseEntry entry;
}

class InvalidEntry extends EntrySaveResult {
  InvalidEntry(Map<String, String> errors) : errors = Map.unmodifiable(errors);
  final Map<String, String> errors;
}

class StorageFailed extends EntrySaveResult {
  const StorageFailed([this.message = 'The entry was not saved. Try again.']);
  final String message;
}

class PreviousPerformance {
  const PreviousPerformance({required this.date, required this.entry});
  final DateTime date;
  final ExerciseEntry entry;
}

class GoalProgress {
  const GoalProgress({required this.completed, required this.goal});
  final int completed;
  final int? goal;
  bool get reached => goal != null && completed >= goal!;
}

enum SyncState { localOnly, neverSynced, syncing, upToDate, failed }

class SyncStatus {
  const SyncStatus({
    required this.state,
    this.pending = 0,
    this.lastSyncedAt,
    this.message,
  });

  final SyncState state;
  final int pending;
  final DateTime? lastSyncedAt;
  final String? message;
}

class SyncResult {
  const SyncResult({required this.pulled, required this.pushed});
  final int pulled;
  final int pushed;
}

class ServiceFailure implements Exception {
  const ServiceFailure(this.message);
  final String message;
  @override
  String toString() => message;
}
