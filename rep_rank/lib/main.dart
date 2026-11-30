import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'components/auth/auth_gate.dart';
import 'components/auth/privacy_acceptance.dart';
import 'components/auth/supabase_auth_gateway.dart';
import 'components/auth/supabase_config.dart';
import 'ui/screens/temporary_auth_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final SupabaseConfig config;
  try {
    config = SupabaseConfig.fromEnvironment();
  } on FormatException {
    runApp(
      const _StartupError(
        'Configure the Supabase URL and public client key, then restart Rep Rank.',
      ),
    );
    return;
  }
  final recoveryStore = DeviceRecoveryIntentStore(config.url.origin);
  final bool recoveryPending;
  try {
    recoveryPending = await recoveryStore.read();
    await Supabase.initialize(
      url: config.url.toString(),
      publishableKey: config.clientKey,
      debug: false,
      authOptions: FlutterAuthClientOptions(
        detectSessionInUri: config.redirectUrl != null,
        detectSessionInUriPredicate: config.matchesCallback,
      ),
    );
  } on Exception {
    runApp(
      const _StartupError(
        'Authentication could not start. Restart Rep Rank to try again.',
      ),
    );
    return;
  }

  final gateway = SupabaseAuthGateway(
    Supabase.instance.client.auth,
    redirectUrl: config.redirectUrl,
    recoveryStore: recoveryStore,
    recoveryPending: recoveryPending,
  );
  runApp(
    MaterialApp(
      title: 'Rep Rank',
      home: AuthGate(
        gateway: gateway,
        privacyStore: DevicePrivacyAcceptanceStore(config.url.origin),
        homeBuilder: (_, _, gateway) =>
            TemporaryAccountScreen(gateway: gateway),
      ),
    ),
  );
}

class _StartupError extends StatelessWidget {
  const _StartupError(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Rep Rank',
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    ),
  );
}
