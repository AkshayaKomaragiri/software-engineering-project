import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/components/auth/auth_gateway.dart';
import 'package:rep_rank/components/auth/supabase_auth_gateway.dart';
import 'package:rep_rank/components/auth/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sdk;

class ProviderFake extends Fake implements sdk.GoTrueClient {
  final events = StreamController<sdk.AuthState>.broadcast();
  sdk.Session? session;
  final calls = <(String, String?, String?)>[];
  Exception? failure;

  @override
  sdk.Session? get currentSession => session;
  @override
  Stream<sdk.AuthState> get onAuthStateChange => events.stream;

  @override
  Future<sdk.AuthResponse> signInWithPassword({
    String? email,
    String? phone,
    required String password,
    String? captchaToken,
  }) async {
    calls.add(('signIn', email, password));
    if (failure case final error?) throw error;
    return sdk.AuthResponse(session: session);
  }

  @override
  Future<sdk.AuthResponse> signUp({
    String? email,
    String? phone,
    required String password,
    String? emailRedirectTo,
    Map<String, dynamic>? data,
    String? captchaToken,
    sdk.OtpChannel channel = sdk.OtpChannel.sms,
  }) async {
    calls.add(('register', email, emailRedirectTo));
    return sdk.AuthResponse();
  }

  @override
  Future<void> resetPasswordForEmail(
    String email, {
    String? redirectTo,
    String? captchaToken,
  }) async => calls.add(('reset', email, redirectTo));

  @override
  Future<sdk.UserResponse> updateUser(
    sdk.UserAttributes attributes, {
    String? emailRedirectTo,
  }) async {
    calls.add(('updatePassword', attributes.password, emailRedirectTo));
    return sdk.UserResponse.fromJson({});
  }

  @override
  Future<void> signOut({
    sdk.SignOutScope scope = sdk.SignOutScope.local,
  }) async {
    calls.add(('signOut', scope.name, null));
    session = null;
    events.add(const sdk.AuthState(sdk.AuthChangeEvent.signedOut, null));
  }
}

const email = 'test@example.test';
const callback = 'reprank://auth/callback';

sdk.Session fixtureSession({String id = 'fixture-uuid', int hours = 1}) {
  final expires =
      DateTime.now().add(Duration(hours: hours)).millisecondsSinceEpoch ~/ 1000;
  final claims = base64UrlEncode(
    utf8.encode(jsonEncode({'exp': expires, 'sub': id})),
  );
  return sdk.Session(
    accessToken: 'fixture.$claims.fixture',
    tokenType: 'bearer',
    user: sdk.User(
      id: id,
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
      email: email,
    ),
  );
}

class MemoryRecoveryIntent implements RecoveryIntentStore {
  bool pending = false;

  @override
  Future<bool> read() async => pending;

  @override
  Future<void> write(bool value) async => pending = value;
}

void main() {
  late ProviderFake provider;
  late SupabaseAuthGateway gateway;

  setUp(() {
    provider = ProviderFake();
    gateway = SupabaseAuthGateway(provider, redirectUrl: callback);
  });
  tearDown(() async {
    await gateway.dispose();
    await provider.events.close();
  });

  test('FR-07 T-AUTH-15: adapter validates before forwarding signup and sends callback', () async {
    await expectLater(
      gateway.register(email, '1234567'),
      throwsA(
        isA<AuthFailure>().having(
          (e) => e.problem,
          'problem',
          AuthProblem.shortPassword,
        ),
      ),
    );
    expect(provider.calls, isEmpty);
    final pending = expectLater(
      gateway.states.map((s) => s.phase),
      emitsInOrder([AuthPhase.signedOut, AuthPhase.confirmationPending]),
    );
    await gateway.register(' $email ', '12345678');
    await pending;
    expect(provider.calls, [('register', email, callback)]);
    expect(gateway.currentAccount, isNull);
  });

  test(
    'UC-05 T-AUTH-16: SDK event controls account identity and local logout',
    () async {
      final expected = expectLater(
        gateway.states.map((s) => s.account?.id),
        emitsInOrder([null, 'fixture-uuid', null]),
      );
      await gateway.signIn(' $email ', 'oldPass');
      provider.session = fixtureSession();
      provider.events.add(
        sdk.AuthState(sdk.AuthChangeEvent.signedIn, provider.session),
      );
      await Future<void>.delayed(Duration.zero);
      expect(gateway.currentAccount?.email, email);
      await gateway.signOut();
      await expected;
      expect(provider.calls, [
        ('signIn', email, 'oldPass'),
        ('signOut', 'local', null),
      ]);
    },
  );

  test('UC-05 T-AUTH-17: socket, timeout, provider failure, and wrong credentials map safely', () async {
    final cases = <Exception, AuthProblem>{
      const SocketException('fixture'): AuthProblem.offline,
      TimeoutException('fixture'): AuthProblem.unavailable,
      const sdk.AuthException('fixture', statusCode: '503'):
          AuthProblem.unavailable,
      const sdk.AuthException(
        'fixture',
        statusCode: '400',
        code: 'invalid_credentials',
      ): AuthProblem.wrongCredentials,
    };
    for (final entry in cases.entries) {
      provider.failure = entry.key;
      await expectLater(
        gateway.signIn(email, '12345678'),
        throwsA(
          isA<AuthFailure>().having((e) => e.problem, 'problem', entry.value),
        ),
      );
    }
  });

  test(
    'P2 §10.1 T-AUTH-18: adapter forwards only valid recovery emails',
    () async {
      await expectLater(
        gateway.resetPassword('broken'),
        throwsA(isA<AuthFailure>()),
      );
      expect(provider.calls, isEmpty);
      await gateway.resetPassword(' $email ');
      expect(provider.calls, [('reset', email, callback)]);
      await expectLater(
        gateway.completePasswordRecovery('12345678'),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.problem,
            'problem',
            AuthProblem.recoveryUnavailable,
          ),
        ),
      );
    },
  );

  test(
    'FR-08 T-AUTH-19: adapter filters recovery session out of account context',
    () async {
      final expected = expectLater(
        gateway.states.map((state) => state.phase),
        emitsInOrder([AuthPhase.signedOut, AuthPhase.recovery]),
      );
      provider.session = fixtureSession();
      provider.events.add(
        sdk.AuthState(sdk.AuthChangeEvent.passwordRecovery, provider.session),
      );
      await expected;
      expect(gateway.currentAccount, isNull);
    },
  );

  test('P2 section 10.1 T-AUTH-21: recovery validates then replaces the password and signs out', () async {
    final recovery = gateway.states.firstWhere(
      (state) => state.phase == AuthPhase.recovery,
    );
    provider.session = fixtureSession();
    provider.events.add(
      sdk.AuthState(sdk.AuthChangeEvent.passwordRecovery, provider.session),
    );
    await recovery;
    await expectLater(
      gateway.completePasswordRecovery('1234567'),
      throwsA(isA<AuthFailure>()),
    );
    expect(provider.calls, isEmpty);
    await gateway.completePasswordRecovery('12345678');
    expect(provider.calls, [
      ('updatePassword', '12345678', null),
      ('signOut', 'local', null),
    ]);
    expect(gateway.currentAccount, isNull);
  });

  test('ADR-03 T-AUTH-22: only configured callback route is accepted', () {
    final config = SupabaseConfig.parse(
      'https://example.test',
      'sb_publishable_fixture',
      redirectUrl: callback,
    );
    expect(config.matchesCallback(Uri.parse('$callback?code=fixture')), isTrue);
    expect(
      config.matchesCallback(Uri.parse('reprank://other/callback')),
      isFalse,
    );
    expect(
      config.matchesCallback(Uri.parse('reprank://auth/incorrect')),
      isFalse,
    );
  });

  test('iOS debug API opt-in accepts only the exact private IPv4 host', () {
    const key = 'sb_publishable_fixture';
    const host = '192.168.4.10';
    expect(
      SupabaseConfig.parse(
        'http://$host:55321',
        key,
        iosDebugApiHost: host,
      ).url.host,
      host,
    );
    expect(
      () => SupabaseConfig.parse('http://$host:55321', key),
      throwsFormatException,
    );
    expect(
      () => SupabaseConfig.parse(
        'http://192.168.4.11:55321',
        key,
        iosDebugApiHost: host,
      ),
      throwsFormatException,
    );
    for (final invalid in ['8.8.8.8', '172.32.0.1', '192.168.4.256']) {
      expect(
        () => SupabaseConfig.parse(
          'http://$invalid:55321',
          key,
          iosDebugApiHost: invalid,
        ),
        throwsFormatException,
      );
    }
  });

  test('ADR-03 T-AUTH-20: accepts public keys and rejects missing or privileged configuration', () {
    String token(String role) =>
        'fixture.${base64UrlEncode(utf8.encode(jsonEncode({'role': role})))}.fixture';
    expect(
      SupabaseConfig.parse('http://127.0.0.1:54321', token('anon')).url.port,
      54321,
    );
    expect(
      SupabaseConfig.parse(
        'https://example.test',
        'sb_publishable_fixture',
        redirectUrl: callback,
      ).redirectUrl,
      callback,
    );
    for (final key in ['', 'sb_secret_fixture', token('service_role')]) {
      expect(
        () => SupabaseConfig.parse('https://example.test', key),
        throwsFormatException,
      );
    }
    expect(
      () =>
          SupabaseConfig.parse('http://example.test', 'sb_publishable_fixture'),
      throwsFormatException,
    );
  });
  test('FR-08 T-AUTH-24: recovery intent survives restart and successful password login clears it', () async {
    final intent = MemoryRecoveryIntent();
    final initial = SupabaseAuthGateway(provider, recoveryStore: intent);
    await initial.resetPassword(email);
    expect(await intent.read(), isTrue);
    await initial.dispose();

    provider.session = fixtureSession();
    final restored = SupabaseAuthGateway(
      provider,
      recoveryStore: intent,
      recoveryPending: await intent.read(),
    );
    addTearDown(restored.dispose);
    expect((await restored.states.first).phase, AuthPhase.recovery);
    expect(restored.currentAccount, isNull);
    await restored.signIn(email, '12345678');
    expect(restored.currentAccount?.id, 'fixture-uuid');
    expect(await intent.read(), isFalse);
  });

  test(
    'FR-08 T-AUTH-25: expired restoration remains locked after refresh failure',
    () async {
      provider.session = fixtureSession(hours: -1);
      final restored = SupabaseAuthGateway(provider);
      addTearDown(restored.dispose);
      final events = expectLater(
        restored.states.map((state) => state.phase),
        emitsInOrder([
          AuthPhase.restoring,
          AuthPhase.signedOut,
          emitsError(isA<AuthFailure>()),
        ]),
      );
      provider.events.addError(const SocketException('fixture'));
      await events;
      expect(restored.currentAccount, isNull);
    },
  );

  test(
    'CON-02 T-AUTH-26: stale provider events cannot replace a newer account',
    () async {
      final newest = fixtureSession(id: 'current-uuid');
      provider.session = newest;
      final states = <AuthState>[];
      final subscription = gateway.states.listen(states.add);
      addTearDown(subscription.cancel);
      provider.events
        ..add(sdk.AuthState(sdk.AuthChangeEvent.signedIn, fixtureSession()))
        ..add(const sdk.AuthState(sdk.AuthChangeEvent.signedOut, null))
        ..add(sdk.AuthState(sdk.AuthChangeEvent.signedIn, newest));
      await Future<void>.delayed(Duration.zero);
      expect(states.map((state) => state.account?.id), [null, 'current-uuid']);
      expect(gateway.currentAccount?.id, 'current-uuid');
    },
  );
}
