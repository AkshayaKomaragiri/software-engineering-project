// Author: Anshika
//
// Weekly workout goal (FR-05, UC-06, P2 milestone 8). Rules from the shared
// build rules:
// - The goal is 1 to 7 sessions a week, or no goal.
// - A week runs Monday to Sunday in the phone's local time.
// - A "session" is a calendar date with at least one live (not deleted)
//   entry, so two workouts on one day count once.
// - Progress starts again each Monday; the goal itself stays.
//
// The goal is kept in the account's own local store, so each account has its
// own goal (CON-02). It is not synced to other devices yet.

import '../../domain/models.dart';
import '../local_store/workout_store.dart';
import '../service_contracts.dart';
import '../sync/sync_record.dart';

class RepRankWeeklyGoalService extends WeeklyGoalService {
  RepRankWeeklyGoalService({
    required this._records,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const settingKey = 'weekly_goal';
  static const minGoal = 1;
  static const maxGoal = 7;
  static const outOfRange = 'Choose a goal from 1 to 7 sessions a week.';
  static const notSaved = 'Your goal was not saved. Try again.';

  final WorkoutRecords _records;
  final DateTime Function() _clock;

  /// Tells listeners that workouts changed, so progress should be re-read.
  void recordsChanged() => notifyListeners();

  @override
  Future<int?> goal() async {
    final stored = int.tryParse(await _records.readSetting(settingKey) ?? '');
    return isValidGoal(stored) ? stored : null;
  }

  /// Saves the goal; null removes it. 0, 8 and other values are refused
  /// and nothing is stored (FR-05 range).
  @override
  Future<void> setGoal(int? value) async {
    if (value != null && !isValidGoal(value)) {
      throw const ServiceFailure(outOfRange);
    }
    try {
      await _records.writeSetting(settingKey, value?.toString());
    } on Exception {
      throw const ServiceFailure(notSaved);
    }
    notifyListeners();
  }

  @override
  Future<GoalProgress> progress() async {
    final history = await _records.workoutHistory();
    return GoalProgress(
      completed: sessionsThisWeek(history, _clock()),
      goal: await goal(),
    );
  }
}

bool isValidGoal(int? value) =>
    value != null &&
    value >= RepRankWeeklyGoalService.minGoal &&
    value <= RepRankWeeklyGoalService.maxGoal;

/// Midnight on the Monday of the week containing [now], local time.
DateTime weekStart(DateTime now) {
  final day = dateOnly(now);
  final daysSinceMonday = day.weekday - DateTime.monday;
  return DateTime(day.year, day.month, day.day - daysSinceMonday);
}

/// FR-05 count: distinct dates from Monday to Sunday of [now]'s week that
/// have at least one live entry.
int sessionsThisWeek(List<Session> history, DateTime now) {
  final start = weekStart(now);
  final end = DateTime(start.year, start.month, start.day + 7);
  final dates = <DateTime>{};
  for (final session in history) {
    final date = dateOnly(session.sessionDate);
    final hasLiveEntry = session.entries.any((entry) => !entry.deleted);
    if (hasLiveEntry && !date.isBefore(start) && date.isBefore(end)) {
      dates.add(date);
    }
  }
  return dates.length;
}
