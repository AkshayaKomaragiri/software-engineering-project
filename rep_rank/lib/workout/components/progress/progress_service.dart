import '../../domain/models.dart';
import '../local_store/workout_records.dart';

class ProgressPoint {
  const ProgressPoint({required this.date, required this.entry});

  final DateTime date;
  final ExerciseEntry entry;

  double get estimatedOneRepMax => entry.estimatedOneRepMax;
}

class ProgressSample {
  const ProgressSample({required this.date, required this.entry});

  final DateTime date;
  final ExerciseEntry entry;
}

class ProgressSummary {
  ProgressSummary(List<ProgressPoint> points)
    : points = List.unmodifiable(points);

  final List<ProgressPoint> points;

  ProgressPoint get latest => points.last;

  ProgressPoint get best => points.reduce(
    (a, b) => a.estimatedOneRepMax >= b.estimatedOneRepMax ? a : b,
  );

  double get changeSinceFirst =>
      latest.estimatedOneRepMax - points.first.estimatedOneRepMax;
}

/// Pure calculation: no database or network access.
ProgressSummary? buildProgressSummary(Iterable<ProgressSample> samples) {
  final highestByDate = <DateTime, ProgressPoint>{};

  for (final sample in samples) {
    if (sample.entry.deleted) continue;

    final date = DateTime(sample.date.year, sample.date.month, sample.date.day);

    final point = ProgressPoint(date: date, entry: sample.entry);
    final existing = highestByDate[date];

    if (existing == null ||
        point.estimatedOneRepMax > existing.estimatedOneRepMax) {
      highestByDate[date] = point;
    }
  }

  if (highestByDate.isEmpty) return null;

  final points = highestByDate.values.toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  return ProgressSummary(points);
}

class ProgressService {
  const ProgressService(this._records);

  final WorkoutRecords _records;

  Future<List<String>> exercisesWithHistory() => _records.loggedExerciseIds();

  Future<ProgressSummary?> summaryFor(String exerciseId) async {
    final entries = await _records.entriesForExercise(exerciseId);
    final samples = <ProgressSample>[];

    for (final entry in entries) {
      if (entry.deleted) continue;

      final session = await _records.workoutById(entry.sessionId);
      if (session == null) continue;

      samples.add(ProgressSample(date: session.sessionDate, entry: entry));
    }

    return buildProgressSummary(samples);
  }
}
