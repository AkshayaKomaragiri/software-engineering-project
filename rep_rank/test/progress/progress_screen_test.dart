import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rep_rank/workout/domain/models.dart';
import 'package:rep_rank/workout/components/local_store/workout_records.dart';
import 'package:rep_rank/workout/components/progress/progress_service.dart';
import 'package:rep_rank/workout/components/progress/progress_screen.dart';

class FakeRecords implements WorkoutRecords {
  final entry = ExerciseEntry(
    id: 'entry-1',
    userId: 'user-a',
    sessionId: 'session-1',
    exerciseId: 'bench_press',
    weight: 100,
    sets: 3,
    reps: 5,
    createdAt: DateTime.utc(2026, 12, 6),
    updatedAt: DateTime.utc(2026, 12, 6),
  );

  @override
  Future<List<String>> loggedExerciseIds() async => ['bench_press'];

  @override
  Future<List<ExerciseEntry>> entriesForExercise(String id) async =>
      id == 'bench_press' ? [entry] : [];

  @override
  Future<Session?> workoutById(String id) async {
    if (id != 'session-1') return null;
    return Session(
      id: id,
      userId: 'user-a',
      sessionDate: DateTime(2026, 12, 6),
      entries: [entry],
    );
  }

  @override
  Future<List<Session>> workoutHistory() async => [];

  @override
  Future<Session?> latestSessionOn(DateTime date) async => null;

  @override
  Future<int> countWorkoutsBetween(DateTime start, DateTime end) async => 0;

  @override
  Future<String?> readSetting(String key) async => null;

  @override
  Future<void> writeSetting(String key, String value) async {}

  @override
  Future<void> save(Session session, ExerciseEntry entry) async {}
}

void main() {
  testWidgets('T-UI-01 FR-04: progress screen shows estimated 1RM', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProgressScreen(service: ProgressService(FakeRecords())),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('Estimated 1RM'), findsOneWidget);
    expect(find.textContaining('116.7 lb'), findsWidgets);
  });
}
