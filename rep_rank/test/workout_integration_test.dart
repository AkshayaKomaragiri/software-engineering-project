import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/rep_rank_app.dart';
import 'package:rep_rank/theme/appearance.dart';
import 'package:rep_rank/workout/workout_home.dart';
import 'package:rep_rank/workout/components/logging/entry_validation.dart';

import 'support/privacy_fixture.dart';
import 'widget_test.dart' show FakeGateway;

final _now = DateTime(2026, 12, 1, 10);
const _second = Account(id: 'second', email: 'second@example.test');

void main() {
  testWidgets('T-INT-UI-01 UC-01 FR-01 FR-02 FR-10 CON-02 privacy acceptance '
      'precedes workout services, recording and review', (tester) async {
    final gateway = FakeGateway();
    final acceptance = MemoryAcceptance();
    final appearance = AppearanceController();
    final fixtures = <_WorkoutFixture>[];
    final cleanup = <String>[];
    var builds = 0;
    var progressBuilds = 0;
    _prepareCleanup(tester, gateway, appearance, fixtures);

    await tester.pumpWidget(
      RepRankApp(
        gateway: gateway,
        privacyStore: acceptance,
        appearance: appearance,
        policy: fixturePolicy('v1'),
        workoutServicesBuilder: (scope, auth) {
          builds++;
          expect(acceptance.records, contains((scope.account.id, 'v1')));
          final fixture = _WorkoutFixture(scope, auth, cleanup);
          fixtures.add(fixture);
          return fixture.services;
        },
        progressBuilder: (context, services) {
          progressBuilds++;
          expect(services, same(fixtures.single.services));
          return const Text(
            'Connected progress view',
            key: Key('connected-progress'),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(builds, 0);
    await tester.enterText(
      find.byKey(const Key('email')),
      'first@example.test',
    );
    await tester.enterText(find.byKey(const Key('password')), '12345678');
    await _press(tester, find.byKey(const Key('sign-in')));

    expect(find.text('Fixture policy'), findsOneWidget);
    expect(builds, 0);
    expect(find.byKey(const Key('record-session')), findsNothing);
    await _press(tester, find.text('Accept privacy policy'));

    expect(builds, 1);
    expect(find.byKey(const Key('record-session')), findsOneWidget);
    expect(find.textContaining('Demo mode'), findsNothing);
    await _press(tester, find.byKey(const Key('record-session')));
    final saveSession = find.widgetWithText(FilledButton, 'Save session');
    expect(tester.widget<FilledButton>(saveSession).onPressed, isNull);
    await _press(tester, find.text('Add exercise'));
    await tester.enterText(find.byKey(const Key('exercise-search')), 'bench');
    await tester.pumpAndSettle();
    await _press(tester, find.byKey(const Key('exercise-bench_press')));
    await tester.enterText(find.byKey(const Key('weight-0')), '135');
    await tester.enterText(find.byKey(const Key('reps-0')), '8');
    await _press(tester, find.text('Add set'));
    await tester.enterText(find.byKey(const Key('weight-1')), '155');
    await tester.enterText(find.byKey(const Key('reps-1')), '5');
    await _saveDraftExercise(tester);

    expect(find.text('8 @ 135 lb · 5 @ 155 lb'), findsOneWidget);
    expect(await fixtures.single.logging.history(), isEmpty);
    await _press(tester, find.text('Add exercise'));
    await tester.enterText(
      find.byKey(const Key('exercise-search')),
      'back squat',
    );
    await tester.pumpAndSettle();
    await _press(tester, find.byKey(const Key('exercise-back_squat')));
    await tester.enterText(find.byKey(const Key('weight-0')), '185');
    await tester.enterText(find.byKey(const Key('reps-0')), '6');
    await _saveDraftExercise(tester);

    expect(await fixtures.single.logging.history(), isEmpty);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Discard this session?'), findsOneWidget);
    await _press(tester, find.text('Keep recording'));
    await _press(tester, saveSession);
    expect(find.text('Session saved'), findsOneWidget);
    final stored = (await fixtures.single.logging.history()).single;
    expect(stored.userId, 'first');
    expect(stored.entries.map((entry) => entry.exerciseId), [
      'bench_press',
      'back_squat',
    ]);
    expect(stored.entries.first.setDetails, [
      (weight: 135.0, reps: 8),
      (weight: 155.0, reps: 5),
    ]);
    await _press(tester, find.text('History').last);
    expect(find.byKey(const Key('session-session-first')), findsOneWidget);
    expect(find.text('2 exercise entries'), findsOneWidget);
    await _press(tester, find.text('Progress').last);
    expect(find.byKey(const Key('connected-progress')), findsOneWidget);
    expect(progressBuilds, greaterThan(0));
    expect(builds, 1);

    await _press(tester, find.text('History').last);
    await _press(tester, find.byKey(const Key('session-session-first')));
    expect(find.text('Workout detail'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Workout detail'), findsNothing);
    expect(find.byKey(const Key('session-session-first')), findsOneWidget);

    await _press(tester, find.byKey(const Key('session-session-first')));
    await _press(tester, find.text('Back Squat'));
    await tester.enterText(find.byKey(const Key('weight-0')), '195');
    await _saveDraftExercise(tester);
    await _press(tester, find.byKey(const Key('entry-done')));
    expect(find.text('1 × 6 @ 195 lb'), findsOneWidget);
    await _press(tester, find.byTooltip('Delete Back Squat'));
    await _press(tester, find.byKey(const Key('confirm-delete')));
    expect(find.text('Back Squat'), findsNothing);
    expect(find.text('Bench Press'), findsOneWidget);
    await _press(tester, find.byTooltip('Delete Bench Press'));
    expect(find.text('Delete this entry?'), findsOneWidget);
    gateway.emit(const AuthState.signedOut());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sign-in')), findsOneWidget);
    expect(find.text('Delete this entry?'), findsNothing);
    expect(find.text('Workout detail'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Progress shows the daily best and refreshes after deletion', (
    tester,
  ) async {
    const account = Account(id: 'first');
    final gateway = FakeGateway()
      ..state = const AuthState.authenticated(account);
    final fixture = _WorkoutFixture(AccountScope(account), gateway, []);
    _prepareCleanup(tester, gateway, AppearanceController(), [fixture]);
    await fixture.logging.recordEntry(
      'bench_press',
      const EntryInput(weight: '100', sets: '3', reps: '6'),
    );
    await fixture.logging.recordEntry(
      'bench_press',
      const EntryInput(weight: '125', sets: '3', reps: '6'),
    );

    await tester.pumpWidget(
      MaterialApp(home: RepRankWorkoutHome(services: fixture.services)),
    );
    await tester.pumpAndSettle();
    await _press(tester, find.text('Progress').last);
    expect(find.text('Estimated 1RM (lb)'), findsOneWidget);
    await _press(tester, find.text('Daily estimates'));
    expect(find.text('150 lb'), findsOneWidget);
    expect(find.text('120 lb'), findsNothing);

    final session = (await fixture.logging.todaysWorkout())!;
    await fixture.logging.deleteEntry(session.entries.last);
    await tester.pumpAndSettle();
    expect(find.text('120 lb'), findsOneWidget);
    expect(find.text('150 lb'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'T-INT-UI-02 FR-08 CON-02 account change drains sync before storage '
    'and rejects a late previous-account service result',
    (tester) async {
      final gateway = FakeGateway()
        ..state = const AuthState.authenticated(Account(id: 'first'));
      final acceptance = MemoryAcceptance()
        ..records.addAll([('first', 'v1'), ('second', 'v1')]);
      final appearance = AppearanceController();
      final fixtures = <_WorkoutFixture>[];
      final cleanup = <String>[];
      final firstResult = Completer<WorkoutUiServices>();
      _prepareCleanup(tester, gateway, appearance, fixtures);

      await tester.pumpWidget(
        RepRankApp(
          gateway: gateway,
          privacyStore: acceptance,
          appearance: appearance,
          policy: fixturePolicy('v1'),
          workoutServicesBuilder: (scope, auth) {
            final fixture = _WorkoutFixture(scope, auth, cleanup);
            fixtures.add(fixture);
            if (scope.account.id == 'first') return firstResult.future;
            return fixture.services;
          },
          progressBuilder: (context, services) => Text(
            'Progress for ${services.scope.account.id}',
            key: const Key('active-account-progress'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(fixtures, hasLength(1));
      expect(fixtures.single.scope.isActive, isTrue);
      expect(find.byKey(const Key('record-session')), findsNothing);

      gateway.emit(const AuthState.authenticated(_second));
      await tester.pumpAndSettle();
      expect(fixtures, hasLength(2));
      expect(fixtures.first.scope.isActive, isFalse);
      expect(fixtures.last.scope.isActive, isTrue);
      expect(cleanup, ['first-sync', 'first-store']);
      expect(find.byKey(const Key('record-session')), findsOneWidget);
      expect(fixtures.first.logging.reads, 0);

      firstResult.complete(fixtures.first.services);
      await tester.pumpAndSettle();
      await _press(tester, find.text('Progress').last);
      expect(find.text('Progress for second'), findsOneWidget);
      expect(find.text('Progress for first'), findsNothing);
      expect(fixtures.first.logging.reads, 0);
      expect(cleanup, ['first-sync', 'first-store']);
      expect(tester.takeException(), isNull);
    },
  );
}

void _prepareCleanup(
  WidgetTester tester,
  FakeGateway gateway,
  AppearanceController appearance,
  List<_WorkoutFixture> fixtures,
) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    for (final fixture in fixtures) {
      await fixture.scope.close();
    }
    appearance.dispose();
    await gateway.events.close();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _press(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _saveDraftExercise(WidgetTester tester) async {
  final save = find.byKey(const Key('entry-save'));
  await tester.scrollUntilVisible(
    save,
    160,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await _press(tester, save);
}

class _WorkoutFixture {
  _WorkoutFixture(this.scope, AuthGateway auth, List<String> cleanup) {
    logging = _TestLogging(scope.account.id, catalog);
    services = WorkoutUiServices(
      scope: scope,
      auth: auth,
      catalog: catalog,
      logging: logging,
      goals: goals,
      sync: sync,
      now: () => _now,
    );
    scope.onClose(() async {
      cleanup.add('${scope.account.id}-store');
      logging.dispose();
      goals.dispose();
    });
    scope.onClose(() async {
      cleanup.add('${scope.account.id}-sync');
      sync.dispose();
    });
  }

  final AccountScope scope;
  final catalog = const ExerciseCatalog();
  final goals = _TestGoals();
  final sync = _TestSync();
  late final _TestLogging logging;
  late final WorkoutUiServices services;
}

class _TestLogging extends WorkoutLoggingService {
  _TestLogging(this.userId, this.catalog);

  final String userId;
  final ExerciseCatalog catalog;
  final _entries = <ExerciseEntry>[];
  int reads = 0;

  Session get _session => Session(
    id: 'session-$userId',
    userId: userId,
    sessionDate: _now,
    entries: _entries,
  );

  @override
  List<Exercise> findExercises(String text) => catalog.search(text);

  @override
  Future<Session?> todaysWorkout() async {
    reads++;
    return _entries.isEmpty ? null : _session;
  }

  @override
  Future<PreviousPerformance?> previousPerformance(String exerciseId) async {
    final matching = _entries.where((entry) => entry.exerciseId == exerciseId);
    if (matching.isEmpty) return null;
    return PreviousPerformance(date: _now, entry: matching.last);
  }

  ExerciseEntry _appendEntry(String exerciseId, List<WorkoutSet> sets) {
    final entry = ExerciseEntry(
      id: 'entry-${_entries.length + 1}',
      userId: userId,
      sessionId: 'session-$userId',
      exerciseId: exerciseId,
      setDetails: sets,
      createdAt: _now,
      updatedAt: _now,
    );
    _entries.add(entry);
    return entry;
  }

  @override
  Future<Session> recordSession(List<SessionExercise> exercises) async {
    for (final item in exercises) {
      _appendEntry(item.exercise.id, item.sets);
    }
    notifyListeners();
    return _session;
  }

  @override
  Future<EntrySaveResult> recordEntry(
    String exerciseId,
    EntryInput input,
  ) async {
    final entry = _appendEntry(exerciseId, checkSets(input).values!);
    notifyListeners();
    return SavedEntry(entry);
  }

  @override
  Future<EntrySaveResult> updateEntry(
    ExerciseEntry entry,
    EntryInput input,
  ) async {
    final updated = entry.copyWith(
      setDetails: checkSets(input).values!,
      updatedAt: _now,
    );
    _entries[_entries.indexWhere((value) => value.id == entry.id)] = updated;
    notifyListeners();
    return SavedEntry(updated);
  }

  @override
  Future<void> deleteEntry(ExerciseEntry entry) async {
    _entries.removeWhere((value) => value.id == entry.id);
    notifyListeners();
  }

  @override
  Future<List<Session>> history() async => _entries.isEmpty ? [] : [_session];

  @override
  Future<Session?> workout(String sessionId) async =>
      sessionId == _session.id && _entries.isNotEmpty ? _session : null;
}

class _TestGoals extends WeeklyGoalService {
  int? _goal;

  @override
  Future<int?> goal() async => _goal;

  @override
  Future<void> setGoal(int? value) async {
    _goal = value;
    notifyListeners();
  }

  @override
  Future<GoalProgress> progress() async =>
      GoalProgress(completed: 0, goal: _goal);
}

class _TestSync extends SyncService {
  @override
  SyncStatus get status => const SyncStatus(state: SyncState.upToDate);

  @override
  Future<SyncResult> syncNow() async => const SyncResult(pulled: 0, pushed: 0);
}
