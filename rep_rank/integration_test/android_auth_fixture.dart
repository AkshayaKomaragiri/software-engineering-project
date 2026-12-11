import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rep_rank/components/auth/account_deletion.dart';
import 'package:rep_rank/components/auth/account_deletion_view.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/components/auth/auth_gate.dart';
import 'package:rep_rank/components/auth/privacy_acceptance.dart';
import 'package:rep_rank/components/auth/supabase_auth_gateway.dart';
import 'package:rep_rank/components/auth/supabase_config.dart';
import 'package:rep_rank/ui/screens/temporary_auth_screens.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Manual fixture entry point for emulator verification only.
/// Production only uses lib/main.dart.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = SupabaseConfig.fromEnvironment();
  const fixtureId = String.fromEnvironment('REP_RANK_ANDROID_FIXTURE_ID');
  const enableDeletion = bool.fromEnvironment(
    'REP_RANK_ANDROID_DELETION_FIXTURE',
  );
  if (!kDebugMode ||
      !Platform.isAndroid ||
      config.url.origin != 'http://10.0.2.2:55321' ||
      !RegExp(r'^[a-zA-Z0-9_-]{8,40}$').hasMatch(fixtureId)) {
    throw StateError(
      'Android fixture needs the disposable emulator stack and a fixture ID.',
    );
  }

  final namespace = 'rep-rank-android-fixture-$fixtureId';
  final storage = SharedPreferencesLocalStorage(persistSessionKey: namespace);
  final privacy = DevicePrivacyAcceptanceStore(namespace);
  final journal = DeviceDeletionJournal(namespace);
  final endpoint = SupabaseDeletionEndpoint(config.url, config.clientKey);
  final sdk = await Supabase.initialize(
    url: config.url.origin,
    publishableKey: config.clientKey,
    debug: false,
    authOptions: FlutterAuthClientOptions(
      detectSessionInUri: false,
      localStorage: storage,
    ),
  );
  final gateway = SupabaseAuthGateway(
    sdk.client.auth,
    deletionEndpoint: endpoint,
    sessionStorage: storage,
  );
  final deletion = AccountDeletionController(
    gateway: gateway,
    journal: journal,
    checkReceipt: endpoint.status,
    clearPrivacyReceipts: (id) async {
      await privacy.removeAccountReceipts(id);
      if (await privacy.accepted(id, 'android-fixture-v1')) {
        throw StateError('Fixture privacy receipt still exists.');
      }
      debugPrint('ANDROID_AUTH_FIXTURE: target privacy receipt cleared');
    },
    purgeAccountFiles: (id) async {
      final file = _file(namespace, id);
      if (await file.exists()) await file.delete();
      debugPrint('ANDROID_AUTH_FIXTURE: target fixture file absent');
    },
    pending: await journal.read(),
    enabled: enableDeletion,
  );
  runApp(
    MaterialApp(
      home: AuthGate(
        gateway: gateway,
        privacyStore: privacy,
        deletion: deletion,
        policy: const PrivacyPolicy(
          version: 'android-fixture-v1',
          text: 'Android test fixture only. This is not the Rep Rank privacy policy.',
        ),
        homeBuilder: (_, scope, auth) => _FixtureHome(
          namespace: namespace,
          scope: scope,
          gateway: gateway,
          deletion: deletion,
        ),
      ),
    ),
  );
}

File _file(String namespace, String accountId) =>
    File('${Directory.systemTemp.path}/$namespace-$accountId.fixture');

class _FixtureHome extends StatefulWidget {
  const _FixtureHome({
    required this.namespace,
    required this.scope,
    required this.gateway,
    required this.deletion,
  });

  final String namespace;
  final AccountScope scope;
  final SupabaseAuthGateway gateway;
  final AccountDeletionController deletion;

  @override
  State<_FixtureHome> createState() => _FixtureHomeState();
}

class _FixtureHomeState extends State<_FixtureHome> {
  late final Future<File> _write;

  @override
  void initState() {
    super.initState();
    _write = _file(
      widget.namespace,
      widget.scope.account.id,
    ).writeAsString('fixture');
    widget.scope.onClose(() async {
      await _write;
      debugPrint('ANDROID_AUTH_FIXTURE: target account scope closed');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Private Android test home'),
          TemporarySignOutButton(gateway: widget.gateway),
          ListenableBuilder(
            listenable: widget.deletion,
            builder: (_, _) => widget.deletion.enabled
                ? AccountDeletionButton(
                    controller: widget.deletion,
                    scope: widget.scope,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );
}
