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

typedef WorkoutSet = ({double weight, int reps});
typedef SessionExercise = ({Exercise exercise, List<WorkoutSet> sets});
typedef SetInput = ({String weight, String reps});

class ExerciseEntry {
  const ExerciseEntry({
    required this.id,
    required this.userId,
    required this.sessionId,
    required this.exerciseId,
    double weight = 0,
    int sets = 0,
    int reps = 0,
    List<WorkoutSet>? setDetails,
    required this.createdAt,
    required this.updatedAt,
    this.deleted = false,
  }) : _measurements = (
         weight: weight,
         sets: sets,
         reps: reps,
         details: setDetails,
       );

  final String id;
  final String userId;
  final String sessionId;
  final String exerciseId;
  final ({double weight, int sets, int reps, List<WorkoutSet>? details})
  _measurements;

  double get weight =>
      _measurements.details?.firstOrNull?.weight ?? _measurements.weight;
  int get sets => _measurements.details?.length ?? _measurements.sets;
  int get reps =>
      _measurements.details?.firstOrNull?.reps ?? _measurements.reps;

  List<WorkoutSet> get setDetails =>
      _measurements.details ??
      List.filled(sets < 0 ? 0 : sets, (weight: weight, reps: reps));
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool deleted;

  double get estimatedOneRepMax => estimateOneRepMax(weight, reps);

  ExerciseEntry copyWith({
    double? weight,
    int? sets,
    int? reps,
    List<WorkoutSet>? setDetails,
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
    setDetails:
        setDetails ??
        (weight == null && sets == null && reps == null
            ? _measurements.details
            : null),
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
  }) : setDetails = null;

  const EntryInput.perSet(this.setDetails) : weight = '', sets = '', reps = '';

  final List<SetInput>? setDetails;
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
