// Author: Anshika
//
// Tests for how the real services are put together for one account
// (FR-09, UC-05, CON-02). Two "devices" share one fake cloud.

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/workout/components/local_store/workout_store.dart';
import 'package:rep_rank/workout/components/service_contracts.dart';
import 'package:rep_rank/workout/domain/models.dart';
import 'package:rep_rank/workout/workout_services.dart';

import 'sync/sync_service_test.dart' show FakeCloud;
import 'widget_test.dart' show FakeGateway;

const _account = Account(id: 'user-a');
const _lift = EntryInput(weight: '135', sets: '3', reps: '8');

Future<WorkoutUiServices> device(
  FakeCloud cloud, {
  List<String>? closed,
  AccountScope? scope,
}) {
  final gateway = FakeGateway()..state = const AuthState.authenticated(_account);
  return buildWorkoutServices(
    scope ?? AccountScope(_account),
    gateway,
    openStore: (accountScope) {
      accountScope.onClose(() async => closed?.add('store'));
      return InMemoryWorkoutStore();
    },
    cloud: (_) => cloud,
  );
}

void main() {
  test('T-WIRE-01 FR-09 UC-05 a workout saved on one device shows in '
      'History on another device after sign-in', () async {
    final cloud = FakeCloud();
    final phone = await device(cloud);
    await pumpEventQueue(); // the sign-in sync finishes
    final saved = await phone.logging.recordEntry('bench_press', _lift);
    expect(saved, isA<SavedEntry>());
    await phone.sync.syncNow();

    final tablet = await device(cloud); // signs in: syncs on its own
    await pumpEventQueue();

    final history = await tablet.logging.history();
    expect(history.single.entries.single.weight, 135);
    expect(tablet.sync.status.state, SyncState.upToDate);
  });

  test('T-WIRE-02 CON-02 on sign-out, sync finishes and stops before the '
      'account\'s store is closed', () async {
    final cloud = FakeCloud();
    final closed = <String>[];
    final scope = AccountScope(_account);
    final services = await device(cloud, closed: closed, scope: scope);
    await pumpEventQueue(); // the sign-in sync finishes

    await services.logging.recordEntry('bench_press', _lift);
    cloud.holdPushes();
    final running = services.sync.syncNow();
    await pumpEventQueue();

    final signOut = scope.close();
    await pumpEventQueue();
    expect(closed, isEmpty, reason: 'an upload is still running');

    cloud.release();
    await running;
    await signOut;
    expect(closed, ['store']);
    expect(cloud.records, hasLength(1));
  });

  test('T-WIRE-03 FR-02 without a cloud, saves still work on this device '
      'and sync reports local only', () async {
    final gateway = FakeGateway()..state = const AuthState.authenticated(_account);
    final services = await buildWorkoutServices(
      AccountScope(_account),
      gateway,
      openStore: (_) => InMemoryWorkoutStore(),
    );
    await services.logging.recordEntry('bench_press', _lift);
    await pumpEventQueue();

    expect((await services.logging.history()).single.entries, hasLength(1));
    expect(services.sync.status.state, SyncState.localOnly);
  });
}
