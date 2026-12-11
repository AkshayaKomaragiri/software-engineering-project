import 'package:flutter/foundation.dart';

import '../../components/auth/account_scope.dart';
import '../../components/auth/auth_gateway.dart';
import '../domain/models.dart';
import 'exercise/exercise_catalog.dart';

abstract class WorkoutLoggingService extends ChangeNotifier {
  Future<Session?> todaysWorkout();
  List<Exercise> findExercises(String text);
  Future<PreviousPerformance?> previousPerformance(String exerciseId);
  Future<Session> recordSession(List<SessionExercise> exercises);
  Future<EntrySaveResult> recordEntry(String exerciseId, EntryInput input);
  Future<EntrySaveResult> updateEntry(ExerciseEntry entry, EntryInput input);
  Future<void> deleteEntry(ExerciseEntry entry);
  Future<List<Session>> history();
  Future<Session?> workout(String sessionId);
}

abstract class WeeklyGoalService extends ChangeNotifier {
  Future<int?> goal();
  Future<void> setGoal(int? value);
  Future<GoalProgress> progress();
}

abstract class SyncService extends ChangeNotifier {
  SyncStatus get status;
  Future<SyncResult> syncNow();
}

/// UI dependencies for one native authenticated account scope.
///
/// Storage and synchronization owners supply account-scoped implementations and
/// register their resource cleanup with [scope]. This module owns no services.
class WorkoutUiServices {
  const WorkoutUiServices({
    required this.scope,
    required this.auth,
    required this.catalog,
    required this.logging,
    required this.goals,
    required this.sync,
    required this.now,
  });

  final AccountScope scope;
  final AuthGateway auth;
  final ExerciseCatalog catalog;
  final WorkoutLoggingService logging;
  final WeeklyGoalService goals;
  final SyncService sync;
  final DateTime Function() now;

  bool get isActive =>
      scope.isActive && auth.currentAccount?.id == scope.account.id;

  void requireActive() {
    if (!isActive) {
      throw const ServiceFailure(
        'This account session has closed. Sign in again.',
      );
    }
  }

  /// Rejects delayed results after account cleanup or an identity change.
  Future<T> guard<T>(Future<T> Function() operation) async {
    requireActive();
    final result = await operation();
    requireActive();
    return result;
  }
}
