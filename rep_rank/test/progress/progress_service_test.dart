import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/workout/domain/models.dart';
import 'package:rep_rank/workout/components/local_store/create_local_store.dart';
import 'package:rep_rank/workout/components/local_store/workout_records.dart';
import 'package:rep_rank/workout/components/progress/progress_service.dart';

ExerciseEntry makeEntry(
  String id,
  String sessionId,
  double weight,
  int reps, {
  bool deleted = false,
}) {
  return ExerciseEntry(
    id: id,
    userId: 'user-a',
    sessionId: sessionId,
    exerciseId: 'bench_press',
    weight: weight,
    sets: 3,
    reps: reps,
    createdAt: DateTime.utc(2026, 12, 1),
    updatedAt: DateTime.utc(2026, 12, 1),
    deleted: deleted,
  );
}

void main() {
  test('T-PROG-01 FR-04: highest estimate per date', () {
    final first = makeEntry('e1', 's1', 100, 5);
    final second = makeEntry('e2', 's2', 120, 5);
    final higher = makeEntry('e3', 's2', 130, 3);
    final third = makeEntry('e4', 's3', 110, 5);

    final result = buildProgressSummary([
      ProgressSample(date: DateTime(2026, 12, 3), entry: third),
      ProgressSample(date: DateTime(2026, 12, 2), entry: second),
      ProgressSample(date: DateTime(2026, 12, 1), entry: first),
      ProgressSample(date: DateTime(2026, 12, 2), entry: higher),
    ]);

    expect(result, isNotNull);
    expect(result!.points, hasLength(3));
    expect(result.points[1].entry.id, 'e3');
    expect(result.points[0].estimatedOneRepMax, closeTo(116.6667, 0.001));
    expect(result.best.estimatedOneRepMax, closeTo(143, 0.001));
    expect(result.latest.estimatedOneRepMax, closeTo(128.3333, 0.001));
    expect(result.changeSinceFirst, closeTo(11.6667, 0.001));
  });

  test('T-PROG-02 FR-04: progress reads stored workout dates', () async {
    final directory = await Directory.systemTemp.createTemp('progress_');
    final db = await initializeDatabase(
      userId: 'user-a',
      directoryPath: directory.path,
    );

    try {
      final records = SqliteWorkoutRecords(db, userId: 'user-a');

      for (var day = 1; day <= 3; day++) {
        final sessionId = 's$day';
        final session = Session(
          id: sessionId,
          userId: 'user-a',
          sessionDate: DateTime(2026, 12, day),
          entries: [],
        );

        await records.save(
          session,
          makeEntry('e$day', sessionId, 100.0 + day * 10, 5),
        );
      }

      final service = ProgressService(records);
      expect(await service.exercisesWithHistory(), ['bench_press']);

      final result = await service.summaryFor('bench_press');

      expect(result, isNotNull);
      expect(result!.points, hasLength(3));
      expect(result.latest.date.day, 3);
      expect(result.best.date.day, 3);
      expect(result.changeSinceFirst, greaterThan(0));
      expect(await service.summaryFor('squat'), isNull);
    } finally {
      await closeLocalDatabase(db);
      await directory.delete(recursive: true);
    }
  });
}
