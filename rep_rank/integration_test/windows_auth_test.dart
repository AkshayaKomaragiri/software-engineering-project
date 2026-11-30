import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rep_rank/components/auth/auth_gate.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/components/auth/privacy_acceptance.dart';
import 'package:rep_rank/components/auth/supabase_auth_gateway.dart';
import 'package:rep_rank/components/auth/supabase_config.dart';
import 'package:rep_rank/ui/screens/temporary_auth_screens.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('T09/T13 and CON-02: native Windows sign-in and privacy', (
    tester,
  ) async {
    // Use Flutter's test text-input channel for repeatable synthetic input.
    tester.testTextInput.register();
    addTearDown(tester.testTextInput.unregister);
    final config = SupabaseConfig.fromEnvironment();
    if (config.url.host != '127.0.0.1' || config.url.port != 55321) {
      throw StateError(
        'The native harness requires the disposable local stack.',
      );
    }
    const restartPhase = String.fromEnvironment('REP_RANK_RESTART_PHASE');
    const restartFixture = String.fromEnvironment('REP_RANK_RESTART_FIXTURE');
    if (restartPhase.isNotEmpty &&
        (restartFixture.isEmpty ||
            !{'persist', 'resume', 'signed-out'}.contains(restartPhase))) {
      throw StateError('Invalid restart fixture configuration.');
    }
    final suffix = restartPhase.isEmpty
        ? DateTime.now().microsecondsSinceEpoch.toString()
        : restartFixture;
    final first = 'rr-native-$suffix-a@example.com';
    final second = 'rr-native-$suffix-b@example.com';
    final password = 'Fixture-only-$suffix!';
    final namespace = 'native-fixture-$suffix';
    const policy = PrivacyPolicy(
      version: 'fixture-v1',
      text: 'Test fixture. This is not the Rep Rank privacy policy.',
    );

    Future<SupabaseAuthGateway> open() async {
      final sdk = await Supabase.initialize(
        url: config.url.toString(),
        publishableKey: config.clientKey,
        debug: false,
        authOptions: FlutterAuthClientOptions(
          detectSessionInUri: false,
          localStorage: SharedPreferencesLocalStorage(
            persistSessionKey: namespace,
          ),
        ),
      );
      final gateway = SupabaseAuthGateway(sdk.client.auth);
      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            gateway: gateway,
            policy: policy,
            privacyStore: DevicePrivacyAcceptanceStore(namespace),
            homeBuilder: (_, scope, auth) => Scaffold(
              body: Column(
                children: [
                  const Text('Private fixture home'),
                  TemporarySignOutButton(gateway: auth),
                ],
              ),
            ),
          ),
        ),
      );
      return gateway;
    }

    Future<void> close(SupabaseAuthGateway gateway) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await gateway.dispose();
      await Supabase.instance.dispose();
    }

    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Future<void> waitFor(String label) async {
      for (var attempt = 0; attempt < 80; attempt++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.text(label).evaluate().isNotEmpty) {
          await tester.pumpAndSettle();
          return;
        }
      }
      final visible = [
        'Sign in',
        'Accept privacy policy',
        'Please wait…',
        ...AuthProblem.values.map((problem) => problem.message),
      ].where((text) => find.text(text).evaluate().isNotEmpty).join(' | ');
      fail('Expected native screen text: $label. Recognized UI: $visible');
    }

    Future<void> form(String email, String secret) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        email,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        secret,
      );
    }

    Future<void> register(String email) async {
      await tap('Register');
      await form(email, password);
      await tap('Create account');
      await waitFor('Accept privacy policy');
      expect(find.text('Private fixture home'), findsNothing);
    }

    var gateway = await open();
    if (restartPhase.isNotEmpty) {
      try {
        switch (restartPhase) {
          case 'persist':
            await waitFor('Sign in');
            await register(first);
            await tap('Accept privacy policy');
            await waitFor('Private fixture home');
            expect(gateway.currentAccount?.email == first, isTrue);
          case 'resume':
            await waitFor('Private fixture home');
            expect(gateway.currentAccount?.email == first, isTrue);
            await tap('Sign out');
            await waitFor('Sign in');
          case 'signed-out':
            await waitFor('Sign in');
            expect(gateway.currentAccount, isNull);
            expect(find.text('Private fixture home'), findsNothing);
        }
      } finally {
        await close(gateway);
      }
      return;
    }
    try {
      await waitFor('Sign in');
      expect(find.text('Private fixture home'), findsNothing);
      await register(first);
      final firstId = gateway.currentAccount!.id;
      await tap('Accept privacy policy');
      await waitFor('Private fixture home');

      await close(gateway);
      gateway = await open();
      await waitFor('Private fixture home');
      expect(gateway.currentAccount?.id == firstId, isTrue);

      await tap('Sign out');
      await waitFor('Sign in');
      await close(gateway);
      gateway = await open();
      await waitFor('Sign in');
      expect(find.text('Private fixture home'), findsNothing);

      await form(first, 'wrong-synthetic-input');
      await tap('Sign in');
      await waitFor(AuthProblem.wrongCredentials.message);
      expect(find.text(first), findsOneWidget);
      expect(find.text('Private fixture home'), findsNothing);
      final passwordField = find.widgetWithText(TextFormField, 'Password');
      await tester.tap(passwordField);
      await tester.pumpAndSettle();
      await tester.enterText(passwordField, password);
      await tester.pumpAndSettle();
      final typedEmail = tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, 'Email'))
          .controller!
          .text;
      final typedPassword = tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, 'Password'))
          .controller!
          .text;
      expect(typedEmail == first, isTrue, reason: 'retry email unchanged');
      expect(
        typedPassword == password,
        isTrue,
        reason: 'retry password entered',
      );
      await tap('Sign in');
      await waitFor('Private fixture home');

      await tap('Sign out');
      await waitFor('Sign in');
      await register(second);
      expect(gateway.currentAccount?.id != firstId, isTrue);
      expect(find.text('Private fixture home'), findsNothing);
      await tap('Accept privacy policy');
      await waitFor('Private fixture home');
      await tap('Sign out');
      await waitFor('Sign in');
    } finally {
      await close(gateway);
    }
  });
}
