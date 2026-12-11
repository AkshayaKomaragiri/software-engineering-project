import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/workout/domain/exercise_progress.dart';
import 'package:rep_rank/workout/domain/models.dart';

void main() {
  test('invalid weights and reps cannot contribute to daily bests', () {
    final validDay = DateTime(2026, 12, 1);
    final invalidDay = DateTime(2026, 12, 2);
    final progress = dailyExerciseProgress([
      _session(validDay, [
        _entry('bench', double.nan, 10),
        _entry('bench', 135, 10),
        _entry('bench', double.infinity, 10),
        _entry('bench', 300, 0),
        _entry('bench', 300, -1),
        _entry('bench', double.maxFinite, 30),
      ]),
      _session(invalidDay, [
        _entry('bench', 0, 10),
        _entry('bench', -135, 10),
        _entry('squat', double.negativeInfinity, 10),
      ]),
    ]);

    expect(progress.keys, ['bench']);
    final point = progress['bench']!.single;
    expect(point.date, DateTime.utc(2026, 12, 1));
    expect(point.estimate, closeTo(180, 0.001));
  });

  test(
    'keeps each exercise’s daily best across sessions and skips deletes',
    () {
      final first = DateTime(2026, 12, 1, 8);
      final later = DateTime(2026, 12, 1, 18);
      final next = DateTime(2026, 12, 3);
      final sessions = [
        _session(next, [_entry('bench', 120, 10)]),
        _session(first, [_entry('bench', 105, 10)]),
        _session(later, [
          _entry('bench', 135, 10),
          _entry('bench', 300, 10, deleted: true),
          _entry('squat', 150, 10),
          _entry('deadlift', 150, 10, deleted: true),
        ]),
      ];

      final progress = dailyExerciseProgress(sessions);
      expect(progress.keys, unorderedEquals(['bench', 'squat']));
      expect(progress['bench']!.map((point) => point.date), [
        DateTime.utc(2026, 12, 1),
        DateTime.utc(2026, 12, 3),
      ]);
      expect(progress['bench']!.first.estimate, closeTo(180, 0.001));
      expect(progress['bench']!.last.estimate, closeTo(160, 0.001));
      expect(progress['squat']!.single.estimate, closeTo(200, 0.001));
    },
  );
}

Session _session(DateTime date, List<ExerciseEntry> entries) => Session(
  id: date.toIso8601String(),
  userId: 'user',
  sessionDate: date,
  entries: entries,
);

ExerciseEntry _entry(
  String exercise,
  double weight,
  int reps, {
  bool deleted = false,
}) => ExerciseEntry(
  id: '$exercise-$weight',
  userId: 'user',
  sessionId: 'session',
  exerciseId: exercise,
  weight: weight,
  sets: 3,
  reps: reps,
  createdAt: DateTime.utc(2026, 12, 4),
  updatedAt: DateTime.utc(2026, 12, 4),
  deleted: deleted,
);
