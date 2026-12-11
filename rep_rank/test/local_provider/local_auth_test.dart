import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/components/auth/supabase_auth_gateway.dart';
import 'package:rep_rank/components/auth/supabase_config.dart';
import 'package:rep_rank/components/auth/account_scope.dart';
import 'package:rep_rank/workout/components/service_contracts.dart';
import 'package:rep_rank/workout/components/local_store/account_scope_storage.dart';
import 'package:rep_rank/workout/components/sync/supabase_cloud_workout_records.dart';
import 'package:rep_rank/workout/domain/models.dart';
import 'package:rep_rank/workout/workout_services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:supabase_flutter/supabase_flutter.dart' as sdk;

const password = 'Local-test-only-123!';
final unique = DateTime.now().microsecondsSinceEpoch;
final emailA = 'rep-rank-$unique-a@example.com';
final emailB = 'rep-rank-$unique-b@example.com';

void main() {
  final environment = Platform.environment;
  final url = environment['REP_RANK_PROVIDER_URL'];
  final clientKey = environment['REP_RANK_PROVIDER_PUBLIC_KEY'];
  if (url == null || clientKey == null) {
    test(
      'Local Supabase provider suite',
      () {},
      skip: 'Opt in with disposable local Supabase configuration.',
    );
    return;
  }
  final config = SupabaseConfig.parse(url, clientKey);
  final confirmation = environment['REP_RANK_CONFIRMATION'] == '1';
  final port = confirmation ? 55421 : 55321;
  if (config.url.host != '127.0.0.1' || config.url.port != port) {
    throw StateError(
      'Real-provider tests require the disposable loopback stack.',
    );
  }

  if (confirmation) {
    _confirmationSuite(url, clientKey);
    return;
  }

  test(
    'FR-07 FR-08 QR-01 CON-02 / T09 T10 T11 T13: real Supabase provider',
    () async {
      final clientA = _client(url, clientKey);
      final clientB = _client(url, clientKey);
      final restoredClient = _client(url, clientKey);
      final gatewayA = SupabaseAuthGateway(clientA.auth);
      final gatewayB = SupabaseAuthGateway(clientB.auth);
      final restoredGateway = SupabaseAuthGateway(restoredClient.auth);
      addTearDown(() async {
        await restoredGateway.dispose();
        await gatewayB.dispose();
        await gatewayA.dispose();
        await restoredClient.dispose();
        await clientB.dispose();
        await clientA.dispose();
      });

      await expectLater(
        gatewayA.register(emailA, '1234567'),
        throwsA(_problem(AuthProblem.shortPassword)),
      );
      expect(clientA.auth.currentSession, isNull);
      await gatewayA.register(emailA, password);
      final first = await _account(gatewayA);
      final ownProfile = await clientA
          .from('profiles')
          .select('user_id')
          .eq('user_id', first.id)
          .single();
      expect(ownProfile['user_id'] == first.id, isTrue);

      await gatewayA.signOut();
      expect((await gatewayA.states.first).phase, AuthPhase.signedOut);
      await expectLater(
        gatewayA.register(emailA, password),
        throwsA(_problem(AuthProblem.duplicateEmail)),
      );
      await expectLater(
        gatewayA.signIn(emailA, 'incorrect-fixture'),
        throwsA(_problem(AuthProblem.wrongCredentials)),
      );
      expect(gatewayA.currentAccount, isNull);
      await gatewayA.signIn(emailA, password);
      expect((await _account(gatewayA)).id == first.id, isTrue);

      final savedSession = clientA.auth.currentSession!;
      await restoredClient.auth.recoverSession(
        jsonEncode(savedSession.toJson()),
      );
      expect((await _account(restoredGateway)).id == first.id, isTrue);

      final row = await clientA
          .from('workout_sessions')
          .insert({'user_id': first.id})
          .select('session_id')
          .single();
      final id = row['session_id'] as String;
      await gatewayB.register(emailB, password);
      final second = await _account(gatewayB);
      expect(second.id != first.id, isTrue);
      expect(
        await clientB
            .from('workout_sessions')
            .select('session_id')
            .eq('session_id', id),
        isEmpty,
      );
      await expectLater(
        clientB.from('workout_sessions').insert({'user_id': first.id}),
        throwsA(
          isA<sdk.PostgrestException>().having(
            (e) => e.code,
            'SQLSTATE',
            '42501',
          ),
        ),
      );
      final preserved = await clientA
          .from('workout_sessions')
          .select('session_id')
          .eq('session_id', id);
      expect(preserved, hasLength(1));

      Future<http.Response> getProfile(String bearer) => http.get(
        config.url.replace(
          path: '/rest/v1/profiles',
          queryParameters: {'select': 'user_id', 'user_id': 'eq.${first.id}'},
        ),
        headers: {'apikey': clientKey, 'Authorization': 'Bearer $bearer'},
      );
      final valid = await getProfile(savedSession.accessToken);
      expect(valid.statusCode, 200);
      expect(jsonDecode(valid.body) as List, hasLength(1));
      final invalid = await getProfile('invalid-local-test-token');
      expect(invalid.statusCode, 401);

      await gatewayA.signOut();
      await gatewayA.signIn(emailB, password);
      expect((await _account(gatewayA)).id == second.id, isTrue);
      expect(
        await clientA
            .from('workout_sessions')
            .select('session_id')
            .eq('session_id', id),
        isEmpty,
      );

      await _verifyWorkoutSync(first, restoredGateway, clientB, restoredClient);

      final expires = DateTime.fromMillisecondsSinceEpoch(
        savedSession.expiresAt! * 1000,
      );
      final remaining = expires.difference(DateTime.now());
      expect(
        remaining.inSeconds < 70,
        isTrue,
        reason: 'Configure jwt_expiry = 60 in the disposable stack.',
      );
      await Future<void>.delayed(
        (remaining.isNegative ? Duration.zero : remaining) +
            const Duration(seconds: 35),
      );
      final expired = await getProfile(savedSession.accessToken);
      expect(expired.statusCode, 401);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

Future<void> _verifyWorkoutSync(
  Account account,
  AuthGateway gateway,
  sdk.SupabaseClient otherAccount,
  sdk.SupabaseClient owner,
) async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final phone = await Directory.systemTemp.createTemp('rep-rank-p3-phone');
  final tablet = await Directory.systemTemp.createTemp('rep-rank-p3-tablet');
  final scopes = <AccountScope>[];

  final cloud = SupabaseCloudWorkoutRecords(owner, userId: account.id);
  Future<WorkoutUiServices> open(Directory directory, {bool online = true}) {
    final scope = AccountScope(account);
    scopes.add(scope);
    return buildWorkoutServices(
      scope,
      gateway,
      openStore: (scope) async => (await openScopedLocalStores(
        scope,
        directoryPath: directory.path,
      )).store,
      cloud: online ? (_) => cloud : null,
    );
  }

  try {
    final offline = await open(phone, online: false);
    final saved = await offline.logging.recordEntry(
      'bench_press',
      const EntryInput.perSet([
        (weight: '135', reps: '10'),
        (weight: '155', reps: '5'),
        (weight: '145', reps: '8'),
      ]),
    ) as SavedEntry;
    await offline.scope.close();

    final reopened = await open(phone);
    expect(
      (await reopened.logging.history()).single.entries.single.weight,
      135,
    );
    await reopened.sync.syncNow();
    expect(reopened.sync.status.pending, 0);

    final secondDevice = await open(tablet);
    await secondDevice.sync.syncNow();
    final received =
        (await secondDevice.logging.history()).single.entries.single;
    expect(received.id, saved.entry.id);
    expect(received.setDetails, [
      (weight: 135.0, reps: 10),
      (weight: 155.0, reps: 5),
      (weight: 145.0, reps: 8),
    ]);
    expect(
      await otherAccount
          .from('exercise_log')
          .select()
          .eq('exercise_log_id', received.id),
      isEmpty,
    );

    final edit = await secondDevice.logging.updateEntry(
      received,
      const EntryInput(weight: '145', sets: '2', reps: '8'),
    ) as SavedEntry;
    await secondDevice.sync.syncNow();
    await reopened.sync.syncNow();
    expect(
      (await reopened.logging.history()).single.entries.single.weight,
      145,
    );

    await secondDevice.logging.deleteEntry(edit.entry);
    await secondDevice.sync.syncNow();
    await reopened.sync.syncNow();
    expect(await reopened.logging.history(), isEmpty);
  } finally {
    for (final scope in scopes.reversed) {
      await scope.close();
    }
    await phone.delete(recursive: true);
    await tablet.delete(recursive: true);
  }
}

Matcher _problem(AuthProblem value) => isA<AuthFailure>().having(
  (error) => error.problem,
  'mapped problem',
  value,
);

Future<Account> _account(AuthGateway gateway) async =>
    (await gateway.states
            .firstWhere((event) => event.account != null)
            .timeout(const Duration(seconds: 10)))
        .account!;

const _callback = 'http://127.0.0.1:55425/auth/callback';

sdk.SupabaseClient _client(String url, String clientKey) => sdk.SupabaseClient(
  url,
  clientKey,
  authOptions: sdk.AuthClientOptions(pkceAsyncStorage: _PkceStorage()),
);

class _PkceStorage implements sdk.GotrueAsyncStorage {
  final _values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _values[key];
  @override
  Future<void> setItem({required String key, required String value}) async =>
      _values[key] = value;
  @override
  Future<void> removeItem({required String key}) async => _values.remove(key);
}

void _confirmationSuite(String url, String clientKey) {
  test('FR-07 FR-08 / T13: local email confirmation and password recovery through PKCE', () async {
    final client = _client(url, clientKey);
    final gateway = SupabaseAuthGateway(client.auth, redirectUrl: _callback);
    final email = 'rep-rank-$unique-confirm@example.com';
    addTearDown(() async {
      await gateway.dispose();
      await client.dispose();
    });

    await gateway.register(email, password);
    expect((await gateway.states.first).phase, AuthPhase.confirmationPending);
    expect(gateway.currentAccount, isNull);
    await expectLater(
      gateway.signIn(email, password),
      throwsA(_problem(AuthProblem.emailNotConfirmed)),
    );
    final confirmation = await _mailCallback(email, 'signup');
    await client.auth.getSessionFromUrl(confirmation);
    final account = await _account(gateway);
    await gateway.signOut();

    await gateway.resetPassword(email);
    final recoveryCallback = await _mailCallback(email, 'recovery');
    final recovery = gateway.states.firstWhere(
      (state) => state.phase == AuthPhase.recovery,
    );
    await client.auth.getSessionFromUrl(recoveryCallback);
    await recovery.timeout(const Duration(seconds: 10));
    expect(gateway.currentAccount, isNull);
    const newPassword = 'Local-reset-fixture-345!';
    await gateway.completePasswordRecovery(newPassword);
    expect((await gateway.states.first).phase, AuthPhase.signedOut);
    await expectLater(
      gateway.signIn(email, password),
      throwsA(_problem(AuthProblem.wrongCredentials)),
    );
    await gateway.signIn(email, newPassword);
    expect((await _account(gateway)).id == account.id, isTrue);
  });
}

Future<Uri> _mailCallback(String email, String type) async {
  final mailbox = Uri.http('127.0.0.1:55424', '/view/latest.html', {
    'query': 'to:$email',
  });
  final pattern = RegExp('href="([^"]+type=$type[^"]*)"');
  for (var attempt = 0; attempt < 20; attempt++) {
    final mail = await http.get(mailbox);
    final match = pattern.firstMatch(mail.body);
    if (mail.statusCode == 200 && match != null) {
      final verify = Uri.parse(match.group(1)!.replaceAll('&amp;', '&'));
      if (verify.host != '127.0.0.1' ||
          verify.port != 55421 ||
          verify.path != '/auth/v1/verify') {
        fail('Unexpected local email verification target.');
      }
      final browser = http.Client();
      try {
        final request = http.Request('GET', verify)..followRedirects = false;
        final response = await browser.send(request);
        expect(response.statusCode, anyOf(302, 303));
        final redirect = Uri.parse(response.headers['location'] ?? '');
        expect(redirect.origin + redirect.path, _callback);
        expect(redirect.queryParameters.containsKey('code'), isTrue);
        return redirect;
      } finally {
        browser.close();
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  fail('No local $type email arrived.');
}
