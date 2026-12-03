import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/components/auth/auth_gate.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/ui/screens/temporary_auth_screens.dart';

import 'support/privacy_fixture.dart';

const first = Account(id: 'first');
const second = Account(id: 'second');
const email = 'user@example.test';
const password = '12345678';

class FakeGateway implements AuthGateway {
  final events = StreamController<AuthState>.broadcast();
  AuthState state = const AuthState.signedOut();
  final calls = <(String, String, String)>[];
  final errors = <AuthProblem>[];
  Completer<void>? waiting;
  bool confirm = false;

  @override
  Account? get currentAccount => state.account;
  @override
  Stream<AuthState> get states => Stream.multi((sink) {
    final subscription = events.stream.listen(sink.add, onError: sink.addError);
    sink.onCancel = subscription.cancel;
    sink.add(state);
  });

  void emit(AuthState next) {
    state = next;
    events.add(next);
  }

  Future<void> _call(String action, String email, String password) async {
    calls.add((action, email, password));
    await waiting?.future;
    if (errors.isNotEmpty) throw AuthFailure(errors.removeAt(0));
  }

  @override
  Future<void> register(String email, String password) async {
    await _call('register', email, password);
    emit(
      confirm
          ? const AuthState.confirmationPending()
          : const AuthState.authenticated(first),
    );
  }

  @override
  Future<void> signIn(String email, String password) async {
    await _call('signIn', email, password);
    emit(const AuthState.authenticated(first));
  }

  @override
  Future<void> resetPassword(String email) => _call('reset', email, '');

  @override
  Future<void> completePasswordRecovery(String password) async {
    await _call('complete', '', password);
    emit(const AuthState.signedOut());
  }

  @override
  Future<void> signOut() async {
    await _call('signOut', '', '');
    emit(const AuthState.signedOut());
  }
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> credentials(
  WidgetTester tester, {
  String secret = password,
}) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Password'),
    secret,
  );
}

void main() {
  late FakeGateway gateway;
  late MemoryAcceptance store;

  setUp(() {
    gateway = FakeGateway();
    store = MemoryAcceptance();
  });
  tearDown(() => gateway.events.close());

  Future<void> mount(
    WidgetTester tester, {
    String version = 'v1',
    bool alreadyAccepted = true,
    bool includePolicy = true,
    void Function(AccountScope)? attach,
  }) async {
    if (alreadyAccepted) store.records.add((first.id, version));
    final attached = <AccountScope>{};
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          gateway: gateway,
          privacyStore: store,
          policy: includePolicy ? fixturePolicy(version) : null,
          homeBuilder: (context, scope, gateway) {
            if (attached.add(scope)) attach?.call(scope);
            return Scaffold(
              body: Column(
                children: [
                  Text('Private ${scope.account.id}'),
                  TextButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          body: Column(
                            children: [
                              const Text('Private detail'),
                              TemporarySignOutButton(gateway: gateway),
                            ],
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Details'),
                  ),
                  TemporarySignOutButton(gateway: gateway),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'FR-08 / T09 T-AUTH-01: login opens private subtree and logout removes its routes',
    (tester) async {
      await mount(tester);
      expect(find.text('Private first'), findsNothing);
      await credentials(tester);
      await tap(tester, 'Sign in');
      expect(gateway.calls, [('signIn', email, password)]);
      expect(find.text('Private first'), findsOneWidget);
      await tap(tester, 'Details');
      expect(find.text('Private detail'), findsOneWidget);
      await tap(tester, 'Sign out');
      expect(find.text('Private detail'), findsNothing);
      expect(find.text('Private first'), findsNothing);
      expect(find.text('Sign in'), findsOneWidget);
      expect(
        Navigator.of(tester.element(find.text('Sign in'))).canPop(),
        isFalse,
      );
    },
  );

  testWidgets(
    'FR-08 / T09 T-AUTH-02: incorrect login preserves email and permits retry',
    (tester) async {
      gateway.errors.add(AuthProblem.wrongCredentials);
      await mount(tester);
      await credentials(tester);
      await tap(tester, 'Sign in');
      expect(find.text(AuthProblem.wrongCredentials.message), findsOneWidget);
      expect(find.text(email), findsOneWidget);
      expect(find.text('Private first'), findsNothing);
      await tap(tester, 'Sign in');
      expect(find.text('Private first'), findsOneWidget);
      expect(gateway.calls, hasLength(2));
    },
  );

  for (final problem in [AuthProblem.offline, AuthProblem.unavailable]) {
    testWidgets(
      'UC-05 A3/A4 T-AUTH-03/${problem.name}: feedback retains email',
      (tester) async {
        gateway.errors.add(problem);
        await mount(tester);
        await credentials(tester);
        await tap(tester, 'Sign in');
        expect(find.text(problem.message), findsOneWidget);
        expect(find.text(email), findsOneWidget);
        expect(find.text('Private first'), findsNothing);
      },
    );
  }

  testWidgets(
    'UC-05 T-AUTH-04: empty login is blocked and submit is disabled while waiting',
    (tester) async {
      await mount(tester);
      await tap(tester, 'Sign in');
      expect(gateway.calls, isEmpty);
      expect(find.text(AuthProblem.invalidEmail.message), findsOneWidget);
      expect(find.text(AuthProblem.missingPassword.message), findsOneWidget);
      gateway.waiting = Completer<void>();
      await credentials(tester);
      await tap(tester, 'Sign in');
      final button = find.widgetWithText(FilledButton, 'Please wait…');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(button);
      expect(gateway.calls, hasLength(1));
      gateway.waiting!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Private first'), findsOneWidget);
    },
  );

  testWidgets(
    'FR-07 / T13 T-AUTH-05: required fields, email format, seven and eight characters',
    (tester) async {
      await mount(tester);
      await tap(tester, 'Register');
      await tap(tester, 'Create account');
      expect(find.text(AuthProblem.invalidEmail.message), findsOneWidget);
      expect(find.text(AuthProblem.missingPassword.message), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'wrong',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        '1234567',
      );
      await tap(tester, 'Create account');
      expect(gateway.calls, isEmpty);
      expect(find.text(AuthProblem.invalidEmail.message), findsOneWidget);
      expect(find.text(AuthProblem.shortPassword.message), findsOneWidget);
      await credentials(tester);
      await tap(tester, 'Create account');
      expect(gateway.calls, [('register', email, password)]);
      expect(find.text('Private first'), findsOneWidget);
    },
  );

  testWidgets(
    'FR-07 / T13 T-AUTH-06: confirmation pending keeps private content closed',
    (tester) async {
      gateway.confirm = true;
      await mount(tester);
      await tap(tester, 'Register');
      await credentials(tester);
      await tap(tester, 'Create account');
      expect(find.textContaining('confirmation link'), findsOneWidget);
      expect(find.text('Private first'), findsNothing);
      expect(gateway.currentAccount, isNull);
    },
  );

  for (final problem in [AuthProblem.duplicateEmail, AuthProblem.rejected]) {
    testWidgets(
      'FR-07 / T13 T-AUTH-07/${problem.name}: registration failure keeps gate closed',
      (tester) async {
        gateway.errors.add(problem);
        await mount(tester);
        await tap(tester, 'Register');
        await credentials(tester);
        await tap(tester, 'Create account');
        expect(gateway.calls, [('register', email, password)]);
        expect(find.text(problem.message), findsOneWidget);
        expect(find.text('Private first'), findsNothing);
      },
    );
  }

  testWidgets(
    'FR-08 T-AUTH-08: restored account opens its home and stream failure revokes stale UI',
    (tester) async {
      gateway.state = const AuthState.authenticated(first);
      await mount(tester);
      expect(find.text('Private first'), findsOneWidget);
      gateway.state = const AuthState.signedOut();
      gateway.events.addError(const AuthFailure(AuthProblem.unavailable));
      await tester.pumpAndSettle();
      expect(find.text(AuthProblem.unavailable.message), findsOneWidget);
      expect(find.text('Private first'), findsNothing);
    },
  );

  testWidgets(
    'CON-02 T-AUTH-09: switch invalidates old scope and waits for cleanup',
    (tester) async {
      gateway.state = const AuthState.authenticated(first);
      store.records.add((second.id, 'v1'));
      final release = Completer<void>();
      final order = <String>[];
      AccountScope? firstScope;
      await mount(
        tester,
        attach: (scope) {
          if (scope.account.id != first.id) return;
          firstScope = scope;
          scope.onClose(() async => order.add('db'));
          scope.onClose(() async {
            order.add('sync');
            await release.future;
          });
        },
      );
      gateway.emit(const AuthState.authenticated(second));
      await tester.pump();
      await tester.pump();
      expect(firstScope!.isActive, isFalse);
      expect(find.text('Private first'), findsNothing);
      expect(find.text('Private second'), findsNothing);
      expect(order, ['sync']);
      release.complete();
      await tester.pumpAndSettle();
      expect(order, ['sync', 'db']);
      expect(find.text('Private second'), findsOneWidget);
    },
  );

  testWidgets(
    'CON-02 T-AUTH-10: failed cleanup blocks next account until retry',
    (tester) async {
      gateway.state = const AuthState.authenticated(first);
      store.records.add((second.id, 'v1'));
      var attempts = 0;
      await mount(
        tester,
        attach: (scope) {
          if (scope.account.id == first.id) {
            scope.onClose(() async {
              if (++attempts == 1) throw StateError('Fixture');
            });
          }
        },
      );
      gateway.emit(const AuthState.authenticated(second));
      await tester.pumpAndSettle();
      expect(find.text('Private second'), findsNothing);
      await tap(tester, 'Could not close the previous account. Retry');
      expect(find.text('Private second'), findsOneWidget);
      expect(attempts, 2);
    },
  );

  testWidgets(
    'P2 §10.1 T-AUTH-11: recovery validates and retries with safe feedback',
    (tester) async {
      await mount(tester);
      await tap(tester, 'Forgot password?');
      await tap(tester, 'Send reset link');
      expect(gateway.calls, isEmpty);
      expect(find.text(AuthProblem.invalidEmail.message), findsOneWidget);
      gateway.errors.add(AuthProblem.unavailable);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        email,
      );
      await tap(tester, 'Send reset link');
      expect(find.text(AuthProblem.unavailable.message), findsOneWidget);
      await tap(tester, 'Send reset link');
      expect(
        find.textContaining('check your email for a reset link'),
        findsOneWidget,
      );
      expect(gateway.calls, [('reset', email, ''), ('reset', email, '')]);
    },
  );

  testWidgets('FR-08 T-AUTH-12: recovery phase never shows workout home', (
    tester,
  ) async {
    gateway.state = const AuthState.recovery();
    await mount(tester);
    expect(find.text('Private first'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New password'),
      password,
    );
    await tap(tester, 'Set new password');
    expect(gateway.calls, [('complete', '', password)]);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets(
    'M10 / CON-02 T-AUTH-13: privacy is persisted per account and policy version',
    (tester) async {
      gateway.state = const AuthState.authenticated(first);
      await mount(tester, alreadyAccepted: false);
      expect(find.text('Private first'), findsNothing);
      store.fail = true;
      await tap(tester, 'Accept privacy policy');
      expect(find.textContaining('Could not save or load'), findsOneWidget);
      expect(find.text('Private first'), findsNothing);
      store.fail = false;
      await tap(tester, 'Accept privacy policy');
      expect(store.records, {(first.id, 'v1')});
      expect(find.text('Private first'), findsOneWidget);
      gateway.emit(const AuthState.authenticated(second));
      await tester.pumpAndSettle();
      expect(find.text('Accept privacy policy'), findsOneWidget);
      expect(find.text('Private second'), findsNothing);
      gateway.emit(const AuthState.authenticated(first));
      await tester.pumpAndSettle();
      expect(find.text('Private first'), findsOneWidget);
      await mount(tester, version: 'v2', alreadyAccepted: false);
      expect(find.text('Accept privacy policy'), findsOneWidget);
      expect(find.text('Private first'), findsNothing);
    },
  );

  testWidgets('M10 T-AUTH-14: missing policy cannot mount the workout home', (
    tester,
  ) async {
    gateway.state = const AuthState.authenticated(first);
    await mount(tester, includePolicy: false);
    expect(find.text('Private first'), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
  });
  testWidgets(
    'CON-02 T-AUTH-27: rapid account return drops the old routes and cleans once',
    (tester) async {
      gateway.state = const AuthState.authenticated(first);
      store.records.add((second.id, 'v1'));
      final closed = Completer<void>();
      final opened = <AccountScope>[];
      var cleanupCalls = 0;
      await mount(
        tester,
        attach: (scope) {
          opened.add(scope);
          if (opened.length == 1) {
            scope.onClose(() async {
              cleanupCalls++;
              await closed.future;
            });
          }
        },
      );
      await tap(tester, 'Details');
      expect(find.text('Private detail'), findsOneWidget);

      gateway.emit(const AuthState.authenticated(second));
      gateway.emit(const AuthState.authenticated(first));
      await tester.pump();
      await tester.pump();
      expect(cleanupCalls, 1);
      expect(opened.single.isActive, isFalse);
      expect(find.text('Private detail'), findsNothing);
      expect(find.text('Private second'), findsNothing);

      closed.complete();
      await tester.pumpAndSettle();
      expect(opened, hasLength(2));
      expect(opened.last.account.id, first.id);
      expect(opened.last.isActive, isTrue);
      expect(cleanupCalls, 1);
      expect(find.text('Private first'), findsOneWidget);
      expect(find.text('Private detail'), findsNothing);
    },
  );
}
