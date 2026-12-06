// Author: Anshika
//
// Weekly goal tests (FR-05, UC-06). Oracles: FR-05's acceptance criterion
// (a goal of 4 is saved and shown as 4) and the shared week rule: Monday to
// Sunday, a session is a date with at least one live entry, progress
// starts again each Monday and the goal stays.

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/workout/components/exercise/exercise_catalog.dart';
import 'package:rep_rank/workout/components/goals/rep_rank_weekly_goal_service.dart';
import 'package:rep_rank/workout/components/local_store/workout_store.dart';
import 'package:rep_rank/workout/components/logging/rep_rank_workout_logging_service.dart';
import 'package:rep_rank/workout/domain/models.dart';

const _lift = EntryInput(weight: '135', sets: '3', reps: '8');

void main() {
  // The week of Monday 30 November to Sunday 6 December 2026.
  var now = DateTime(2026, 12, 1, 10);
  late InMemoryWorkoutStore store;
  late RepRankWeeklyGoalService goals;
  late RepRankWorkoutLoggingService logging;

  Future<ExerciseEntry> logOn(DateTime when) async {
    now = when;
    final saved = await logging.recordEntry('bench_press', _lift);
    return (saved as SavedEntry).entry;
  }

  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    store = InMemoryWorkoutStore();
    goals = RepRankWeeklyGoalService(records: store, clock: () => now);
    logging = RepRankWorkoutLoggingService(
      userId: 'user-a',
      records: store,
      catalog: const ExerciseCatalog(),
      clock: () => now,
    );
  });

  tearDown(() {
    goals.dispose();
    logging.dispose();
  });

  test('T-GOAL-01 FR-05 a goal of 4 is saved and read back as 4', () async {
    await goals.setGoal(4);
    expect(await goals.goal(), 4);
    expect((await goals.progress()).goal, 4);
  });

  test('T-GOAL-02 FR-05 goals of 0 and 8 are refused and the saved goal '
      'is unchanged; 1 and 7 are accepted', () async {
    await goals.setGoal(4);
    await expectLater(goals.setGoal(0), throwsA(isA<ServiceFailure>()));
    await expectLater(goals.setGoal(8), throwsA(isA<ServiceFailure>()));
    expect(await goals.goal(), 4);

    await goals.setGoal(1);
    expect(await goals.goal(), 1);
    await goals.setGoal(7);
    expect(await goals.goal(), 7);
  });

  test('T-GOAL-03 UC-06 choosing "no weekly goal" removes the goal',
      () async {
    await goals.setGoal(3);
    await goals.setGoal(null);
    expect(await goals.goal(), isNull);
    expect((await goals.progress()).reached, isFalse);
  });

  test('T-GOAL-04 FR-05 a Sunday workout counts for its week; on Monday '
      'progress starts again and the goal stays', () async {
    await goals.setGoal(2);
    await logOn(DateTime(2026, 11, 30, 18)); // Monday
    await logOn(DateTime(2026, 12, 6, 23, 30)); // Sunday night

    final sunday = await goals.progress();
    expect(sunday.completed, 2);
    expect(sunday.reached, isTrue);

    now = DateTime(2026, 12, 7, 0, 5); // Monday, just after midnight
    final monday = await goals.progress();
    expect(monday.completed, 0);
    expect(monday.goal, 2);
  });

  test('T-GOAL-05 FR-05 a session is a date: two workouts on one day count '
      'once, and a day whose entries were all deleted does not count',
      () async {
    await logOn(DateTime(2026, 11, 30, 8));
    await logOn(DateTime(2026, 11, 30, 19));
    final removed = await logOn(DateTime(2026, 12, 2, 8));
    await logging.deleteEntry(removed);
    await logOn(DateTime(2026, 11, 29, 8)); // Sunday of the previous week

    now = DateTime(2026, 12, 3, 12);
    expect((await goals.progress()).completed, 1);
  });

  test('T-GOAL-06 FR-05 the week starts on Monday at midnight', () {
    expect(weekStart(DateTime(2026, 12, 6, 23, 59)), DateTime(2026, 11, 30));
    expect(weekStart(DateTime(2026, 12, 7, 0, 1)), DateTime(2026, 12, 7));
    expect(weekStart(DateTime(2026, 12, 2, 12)), DateTime(2026, 11, 30));
  });
}
