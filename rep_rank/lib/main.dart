import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'components/auth/account_deletion.dart';
import 'components/auth/privacy_acceptance.dart';
import 'components/auth/supabase_auth_gateway.dart';
import 'components/auth/load_supabase_config.dart';
import 'components/auth/supabase_config.dart';
import 'rep_rank_app.dart';
import 'theme/appearance.dart';
import 'theme/rep_rank_theme.dart';
import 'workout/components/local_store/workout_store.dart';
import 'workout/components/sync/supabase_cloud_workout_records.dart';
import 'workout/workout_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final SupabaseConfig config;
  try {
    config = await loadSupabaseConfig(
      iosDebugApiHost:
          kDebugMode && !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
          ? const String.fromEnvironment('REP_RANK_IOS_DEV_API_HOST')
          : '',
    );
  } on FormatException {
    runApp(
      const _StartupError(
        'Configure the Supabase URL and public client key, then restart Rep Rank.',
      ),
    );
    return;
  }
  final recoveryStore = DeviceRecoveryIntentStore(config.url.origin);
  final journal = DeviceDeletionJournal(config.url.origin);
  final privacyStore = DevicePrivacyAcceptanceStore(config.url.origin);
  final endpoint = SupabaseDeletionEndpoint(config.url, config.clientKey);
  // Match the SDK's existing key so previously persisted sessions still restore.
  final sessionStorage = SharedPreferencesLocalStorage(
    persistSessionKey: 'sb-${config.url.host.split(".").first}-auth-token',
  );
  final bool recoveryPending;
  final DeletionIntent? pendingDeletion;
  try {
    recoveryPending = await recoveryStore.read();
    pendingDeletion = await journal.read();
    await Supabase.initialize(
      url: config.url.toString(),
      publishableKey: config.clientKey,
      debug: false,
      authOptions: FlutterAuthClientOptions(
        localStorage: sessionStorage,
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
    deletionEndpoint: endpoint,
    sessionStorage: sessionStorage,
  );
  final appearance = await AppearanceController.restore(
    SharedPreferencesAppearanceStore(),
  );
  runApp(
    RepRankApp(
      gateway: gateway,
      privacyStore: privacyStore,
      appearance: appearance,
      // Supply the reviewed policy and owner adapters here during integration.
      // U-7/T-5 approval and owner-provided SQLite purge are prerequisites.
      deletion: AccountDeletionController(
        gateway: gateway,
        journal: journal,
        checkReceipt: endpoint.status,
        clearPrivacyReceipts: privacyStore.removeAccountReceipts,
        purgeAccountFiles: null,
        pending: pendingDeletion,
      ),
      // Real logging, goal and sync services (Anshika). The in-memory store
      // is a stand-in until the account-scoped SQLite store is merged: swap
      // openStore for it. Until then, records come back from the cloud.
      workoutServicesBuilder: (scope, auth) => buildWorkoutServices(
        scope,
        auth,
        openStore: (_) => InMemoryWorkoutStore(),
        cloud: (userId) => SupabaseCloudWorkoutRecords(
          Supabase.instance.client,
          userId: userId,
        ),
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
    theme: repRankTheme(),
    darkTheme: repRankTheme(brightness: Brightness.dark),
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
