// Author: Anshika
//
// Builds the real workout services for one signed-in account and plugs them
// into the app through RepRankApp.workoutServicesBuilder.
//
// Cleanup order matters (CON-02). AccountScope runs cleanup newest first,
// so we register in this order:
//   1. the store (registered by [OpenWorkoutStore]) closes last,
//   2. the services are disposed second,
//   3. sync (registered by RepRankSyncService.attach) stops first.
// That way nothing writes to a store that is already closed.

import 'dart:async';

import '../components/auth/account_scope.dart';
import '../components/auth/auth_gateway.dart';
import 'components/exercise/exercise_catalog.dart';
import 'components/goals/rep_rank_weekly_goal_service.dart';
import 'components/local_store/workout_store.dart';
import 'components/logging/rep_rank_workout_logging_service.dart';
import 'components/service_contracts.dart';
import 'components/sync/cloud_workout_records.dart';
import 'components/sync/rep_rank_sync_service.dart';
import 'domain/models.dart';

/// Opens this account's store and registers its close on [scope].
typedef OpenWorkoutStore = FutureOr<WorkoutStore> Function(AccountScope scope);

/// The cloud client for one account, or null to run on this device only.
typedef CloudForAccount = CloudWorkoutRecords? Function(String userId);

Future<WorkoutUiServices> buildWorkoutServices(
  AccountScope scope,
  AuthGateway auth, {
  required OpenWorkoutStore openStore,
  CloudForAccount? cloud,
  ExerciseCatalog catalog = const ExerciseCatalog(),
  DateTime Function() now = DateTime.now,
}) async {
  final store = await openStore(scope);
  final userId = scope.account.id;
  final logging = RepRankWorkoutLoggingService(
    userId: userId,
    records: store,
    catalog: catalog,
    clock: now,
  );
  final goals = RepRankWeeklyGoalService(records: store, clock: now);
  late final RepRankSyncService sync;
  scope.onClose(() async {
    logging.dispose();
    goals.dispose();
    sync.dispose();
  });
  sync = RepRankSyncService.attach(
    scope: scope,
    local: store,
    cloud: cloud?.call(userId),
    clock: now,
  );
  _refreshAfterSync(sync, logging, goals);
  // Sync runs after sign-in (coding brief), so another device's workouts
  // show up without a manual refresh. A failure only shows in sync.status.
  unawaited(sync.syncNow().then((_) {}, onError: (Object _) {}));
  return WorkoutUiServices(
    scope: scope,
    auth: auth,
    catalog: catalog,
    logging: logging,
    goals: goals,
    sync: sync,
    now: now,
  );
}

/// When a sync finishes, records from the cloud may have changed what
/// Today, History and the goal card show, so their screens reload.
void _refreshAfterSync(
  SyncService sync,
  RepRankWorkoutLoggingService logging,
  RepRankWeeklyGoalService goals,
) {
  var previous = sync.status.state;
  sync.addListener(() {
    final current = sync.status.state;
    final finished =
        previous == SyncState.syncing && current == SyncState.upToDate;
    previous = current;
    if (finished) {
      logging.recordsChanged();
      goals.recordsChanged();
    }
  });
}
