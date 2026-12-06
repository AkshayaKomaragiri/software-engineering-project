import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/components/auth/auth_gate.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/ui/screens/account_screen.dart';
import 'package:rep_rank/ui/screens/auth_screen.dart';

import 'support/privacy_fixture.dart';
import 'widget_test.dart' show FakeGateway;

const _email = 'user@example.test';
const _password = '12345678';
const _first = Account(id: 'first', email: _email);
const _second = Account(id: 'second', email: 'other@example.test');

void main() {
  late FakeGateway gateway;
  late MemoryAcceptance privacyStore;
  late List<AccountScope> restrictedScopes;
  late int homeBuilds;

  setUp(() {
    gateway = FakeGateway();
    privacyStore = MemoryAcceptance();
    restrictedScopes = [];
    homeBuilds = 0;
  });

  tearDown(() => gateway.events.close());

  Future<void> mount(WidgetTester tester, {bool includePolicy = true}) async {
    privacyStore.records.add((_first.id, 'v1'));
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          gateway: gateway,
          privacyStore: privacyStore,
          policy: includePolicy ? fixturePolicy('v1') : null,
          authScreensBuilder: repRankAuthScreens,
          restrictedAccountBuilder: (context, scope, gateway, accountAction) {
            if (!restrictedScopes.contains(scope)) restrictedScopes.add(scope);
            return AccountScreen(
              account: scope.account,
              gateway: gateway,
              awaitingPrivacyPolicy: true,
              accountAction: accountAction,
            );
          },
          homeBuilder: (context, scope, gateway) {
            homeBuilds++;
            return Scaffold(body: Text('Workout home ${scope.account.id}'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(
    WidgetTester tester,
    String key, {
    bool settle = true,
  }) async {
    final button = find.byKey(ValueKey(key));
    await tester.ensureVisible(button);
    await tester.tap(button);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> credentials(WidgetTester tester) async {
    await tester.enterText(find.byKey(const ValueKey('email')), _email);
    await tester.enterText(find.byKey(const ValueKey('password')), _password);
  }

  testWidgets(
    'T-INT-AUTH-01 UC-05 sign-in disables duplicate submits and retries through AuthGate',
    (tester) async {
      gateway.errors.add(AuthProblem.wrongCredentials);
      await mount(tester);
      await credentials(tester);
      gateway.waiting = Completer<void>();

      await press(tester, 'sign-in', settle: false);
      final submit = find.byKey(const ValueKey('sign-in'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('email')))
            .enabled,
        isFalse,
      );
      await tester.tap(submit);
      expect(gateway.calls, [('signIn', _email, _password)]);
      expect(homeBuilds, 0);

      gateway.waiting!.complete();
      await tester.pumpAndSettle();
      expect(find.text(AuthProblem.wrongCredentials.message), findsOneWidget);
      expect(find.text(_email), findsOneWidget);
      expect(find.text('Workout home first'), findsNothing);

      gateway.waiting = null;
      await press(tester, 'sign-in');
      expect(find.text('Workout home first'), findsOneWidget);
      expect(gateway.calls, hasLength(2));
    },
  );

  testWidgets(
    'T-INT-AUTH-02 FR-07 registration confirmation keeps private content closed',
    (tester) async {
      gateway.confirm = true;
      await mount(tester);
      await press(tester, 'create-account-mode');
      await credentials(tester);
      await press(tester, 'create-account');

      expect(gateway.calls, [('register', _email, _password)]);
      expect(find.byKey(const ValueKey('confirmation-notice')), findsOneWidget);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget);
      expect(gateway.currentAccount, isNull);
      expect(homeBuilds, 0);
      expect(find.byType(AccountScreen), findsNothing);
    },
  );

  testWidgets(
    'T-INT-AUTH-03 U-6 reset request retries without exposing account existence',
    (tester) async {
      await mount(tester);
      await press(tester, 'reset-password-mode');
      await tester.enterText(find.byKey(const ValueKey('email')), _email);
      gateway.errors.add(AuthProblem.unavailable);
      await press(tester, 'send-reset-email');
      expect(find.text(AuthProblem.unavailable.message), findsOneWidget);
      expect(find.text(_email), findsOneWidget);
      expect(homeBuilds, 0);

      await press(tester, 'send-reset-email');
      expect(gateway.calls, [('reset', _email, ''), ('reset', _email, '')]);
      expect(find.byKey(const ValueKey('auth-message')), findsOneWidget);
      expect(
        find.textContaining('check your email for a reset link'),
        findsOneWidget,
      );
      expect(homeBuilds, 0);
    },
  );

  testWidgets(
    'T-INT-AUTH-04 U-6 recovery validates confirmation and returns to signed-out UI',
    (tester) async {
      gateway.state = const AuthState.recovery();
      await mount(tester);
      expect(find.byKey(const ValueKey('email')), findsNothing);
      expect(homeBuilds, 0);
      await tester.enterText(find.byKey(const ValueKey('password')), _password);
      await tester.enterText(
        find.byKey(const ValueKey('confirm-password')),
        'different-password',
      );
      await press(tester, 'update-password');
      expect(gateway.calls, isEmpty);
      expect(find.byKey(const ValueKey('update-password')), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('confirm-password')),
        _password,
      );
      await press(tester, 'update-password');
      expect(gateway.calls, [('complete', '', _password)]);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget);
      expect(gateway.currentAccount, isNull);
      expect(homeBuilds, 0);
    },
  );

  testWidgets(
    'T-INT-AUTH-05 U-7 CON-02 restricted account stays closed while sign-out retries',
    (tester) async {
      gateway.state = const AuthState.authenticated(_first);
      await mount(tester, includePolicy: false);
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('awaiting-privacy-policy')),
        findsOneWidget,
      );
      expect(find.text('Delete account'), findsNothing);
      expect(homeBuilds, 0);
      gateway.errors.add(AuthProblem.unavailable);
      gateway.waiting = Completer<void>();

      await press(tester, 'sign-out', settle: false);
      final signOut = find.byKey(const ValueKey('sign-out'));
      expect(tester.widget<OutlinedButton>(signOut).onPressed, isNull);
      await tester.tap(signOut);
      expect(gateway.calls, [('signOut', '', '')]);
      gateway.waiting!.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('account-sign-out-error')),
        findsOneWidget,
      );
      expect(find.text(AuthProblem.unavailable.message), findsOneWidget);
      expect(gateway.currentAccount?.id, _first.id);
      expect(homeBuilds, 0);

      gateway.waiting = null;
      await press(tester, 'sign-out');
      expect(find.byType(AccountScreen), findsNothing);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget);
      expect(gateway.currentAccount, isNull);
      expect(restrictedScopes.single.isActive, isFalse);
      expect(gateway.calls, hasLength(2));
    },
  );

  testWidgets(
    'T-INT-AUTH-06 CON-02 restricted account switches scope without mounting workouts',
    (tester) async {
      gateway.state = const AuthState.authenticated(_first);
      await mount(tester, includePolicy: false);
      expect(
        tester.widget<AccountScreen>(find.byType(AccountScreen)).account.id,
        _first.id,
      );
      gateway.emit(const AuthState.authenticated(_second));
      await tester.pumpAndSettle();

      expect(restrictedScopes, hasLength(2));
      expect(restrictedScopes.first.isActive, isFalse);
      expect(restrictedScopes.last.isActive, isTrue);
      expect(
        tester.widget<AccountScreen>(find.byType(AccountScreen)).account.id,
        _second.id,
      );
      expect(find.text(_email), findsNothing);
      expect(find.text('Delete account'), findsNothing);
      expect(homeBuilds, 0);
    },
  );
}
