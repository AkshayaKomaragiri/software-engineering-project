import 'models.dart';

typedef ProgressPoint = ({DateTime date, double estimate});

/// Groups valid, active entries by exercise and workout day.
Map<String, List<ProgressPoint>> dailyExerciseProgress(
  Iterable<Session> sessions,
) {
  final bestByExercise = <String, Map<DateTime, double>>{};
  for (final session in sessions) {
    final date = session.sessionDate;
    final day = DateTime.utc(date.year, date.month, date.day);
    for (final entry in session.entries) {
      if (entry.deleted) continue;
      final estimate = _validEstimate(entry);
      if (estimate == null) continue;
      final bestByDay = bestByExercise.putIfAbsent(entry.exerciseId, () => {});
      bestByDay.update(
        day,
        (best) => estimate > best ? estimate : best,
        ifAbsent: () => estimate,
      );
    }
  }
  return bestByExercise.map((id, bestByDay) {
    final days = bestByDay.keys.toList()..sort();
    return MapEntry(id, [
      for (final day in days) (date: day, estimate: bestByDay[day]!),
    ]);
  });
}

double? _validEstimate(ExerciseEntry entry) {
  double? best;
  for (final set in entry.setDetails) {
    if (!set.weight.isFinite || set.weight <= 0 || set.reps <= 0) continue;
    final estimate = estimateOneRepMax(set.weight, set.reps);
    if (estimate.isFinite && (best == null || estimate > best)) best = estimate;
  }
  return best;
}
