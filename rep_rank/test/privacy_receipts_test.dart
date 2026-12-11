import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/components/auth/privacy_acceptance.dart';
import 'package:rep_rank/components/auth/windows_auth_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Windows auth and privacy writes share preferences and keep the old session key', () async {
    final preferences = _Preferences()
      ..values['flutter.sb-project-auth-token'] = 'old-session';
    final auth = WindowsAuthStorage(
      'sb-project-auth-token',
      preferences: preferences,
    );
    final privacy = DevicePrivacyAcceptanceStore(
      'project',
      preferences: preferences,
      cloud: _Cloud()..online = false,
    );

    expect(await auth.accessToken(), 'old-session');
    await privacy.accept('alice', 'v1');
    await auth.persistSession('refreshed-session');
    await auth.setItem(key: 'verifier', value: 'value');
    await auth.removeItem(key: 'verifier');
    expect(await auth.accessToken(), 'refreshed-session');
    expect(await auth.getItem(key: 'verifier'), isNull);
    expect(await privacy.accepted('alice', 'v1'), isTrue);
    await auth.removePersistedSession();
    expect(await auth.hasAccessToken(), isFalse);
    expect(await privacy.accepted('alice', 'v1'), isTrue);
  });

  test(
    'recognizes and caches a cloud receipt for the exact account and version',
    () async {
      final remote = _Cloud();
      final acceptedAt = DateTime.utc(2026, 12, 4);
      remote.receipts[('alice', 'v1')] = acceptedAt;
      final store = DevicePrivacyAcceptanceStore(
        'project',
        preferences: _Preferences(),
        cloud: remote,
      );

      expect(await store.accepted('alice', 'v1'), isTrue);
      expect(await store.accepted('alice', 'v2'), isFalse);
      expect(await store.accepted('bob', 'v1'), isFalse);
      remote.online = false;
      expect(await store.accepted('alice', 'v1'), isTrue);
    },
  );

  test(
    'retains offline acceptance across restart and retries for its account',
    () async {
      final remote = _Cloud()..online = false;
      final preferences = _Preferences();
      final acceptedAt = DateTime.utc(2026, 12, 4, 14);
      var now = acceptedAt;
      DevicePrivacyAcceptanceStore openStore() => DevicePrivacyAcceptanceStore(
        'project',
        preferences: preferences,
        cloud: remote,
        clock: () => now,
      );

      final first = openStore();
      expect(await first.accepted('alice', 'v1'), isFalse);
      await first.accept('alice', 'v1');
      await first.syncPending('alice', () => true);
      expect(remote.receipts, isEmpty);

      now = now.add(const Duration(hours: 2));
      final reopened = openStore();
      expect(await reopened.accepted('alice', 'v1'), isTrue);
      await reopened.accept('alice', 'v1');
      remote.online = true;
      await reopened.syncPending('bob', () => true);
      await reopened.syncPending('alice', () => false);
      expect(remote.receipts, isEmpty);

      await reopened.syncPending('alice', () => true);
      expect(remote.receipts, {('alice', 'v1'): acceptedAt});
      final attempts = remote.uploadAttempts;
      await reopened.syncPending('alice', () => true);
      expect(remote.uploadAttempts, attempts);

      await reopened.removeAccountReceipts('alice');
      expect(preferences.values, isEmpty);
    },
  );
}

class _Cloud implements PrivacyReceiptCloud {
  bool online = true;
  int uploadAttempts = 0;
  final receipts = <(String, String), DateTime>{};

  @override
  Future<bool> contains(String accountId, String version) async {
    if (!online) throw const SocketException('offline');
    return receipts.containsKey((accountId, version));
  }

  @override
  Future<void> record(
    String accountId,
    String version,
    DateTime acceptedAt,
  ) async {
    uploadAttempts++;
    if (!online) throw const SocketException('offline');
    receipts.putIfAbsent((accountId, version), () => acceptedAt);
  }
}

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};

  @override
  Future<Set<String>> getKeys({Set<String>? allowList}) async =>
      values.keys.toSet();

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  Future<void> clear({Set<String>? allowList}) async =>
      values.removeWhere((key, _) => allowList!.contains(key));
}
