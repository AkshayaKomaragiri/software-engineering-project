import 'package:shared_preferences/shared_preferences.dart';

class PrivacyPolicy {
  const PrivacyPolicy({required this.version, required this.text});

  final String version;
  final String text;
}

abstract interface class PrivacyAcceptanceStore {
  Future<bool> accepted(String accountId, String policyVersion);
  Future<void> accept(String accountId, String policyVersion);
}

abstract interface class PrivacyReceiptCloud {
  Future<bool> contains(String accountId, String version);
  Future<void> record(String accountId, String version, DateTime acceptedAt);
}

/// Account-scoped local acceptance and durable pending uploads.
class DevicePrivacyAcceptanceStore implements PrivacyAcceptanceStore {
  DevicePrivacyAcceptanceStore(
    this.project, {
    SharedPreferencesAsync? preferences,
    this.cloud,
    DateTime Function()? clock,
  }) : _preferences = preferences ?? SharedPreferencesAsync(),
       _clock = clock ?? DateTime.now;

  final String project;
  final PrivacyReceiptCloud? cloud;
  final SharedPreferencesAsync _preferences;
  final DateTime Function() _clock;

  Future<void> _writes = Future.value();

  String _prefix(String accountId) =>
      'privacy.${Uri.encodeComponent(project)}.$accountId.';

  String _key(String accountId, String version) =>
      '${_prefix(accountId)}${Uri.encodeComponent(version)}';

  String _receiptPrefix(String accountId) => '${_prefix(accountId)}receipt.';

  String _receiptKey(String accountId, String version) =>
      '${_receiptPrefix(accountId)}${Uri.encodeComponent(version)}';

  // A timestamp is pending. This marker remembers a confirmed cloud receipt.
  static const _confirmed = 'confirmed';

  @override
  Future<bool> accepted(String accountId, String policyVersion) async {
    final remote = cloud;
    if (remote == null) {
      return await _preferences.getBool(_key(accountId, policyVersion)) ??
          false;
    }
    final key = _receiptKey(accountId, policyVersion);
    if (await _preferences.getString(key) != null) return true;
    final bool found;
    try {
      found = await remote.contains(accountId, policyVersion);
    } on Exception {
      // With no local receipt, the user can accept while the cloud is offline.
      return false;
    }
    if (found) {
      await _enqueue(() async {
        if (await _preferences.getString(key) == null) {
          await _preferences.setString(key, _confirmed);
        }
      });
    }
    return found;
  }

  @override
  Future<void> accept(String accountId, String policyVersion) =>
      _enqueue(() async {
        if (cloud == null) {
          await _preferences.setBool(_key(accountId, policyVersion), true);
          return;
        }
        final key = _receiptKey(accountId, policyVersion);
        if (await _preferences.getString(key) != null) return;
        await _preferences.setString(key, _clock().toUtc().toIso8601String());
      });

  /// Retry every queued policy version for the active account.
  Future<void> syncPending(String accountId, bool Function() isActive) async {
    final remote = cloud;
    if (remote == null || !isActive()) return;
    final prefix = _receiptPrefix(accountId);
    final keys = await _preferences.getKeys();
    for (final key in keys.where((key) => key.startsWith(prefix))) {
      if (!isActive()) return;
      final saved = await _preferences.getString(key);
      final acceptedAt = DateTime.tryParse(saved ?? '');
      if (acceptedAt == null || !isActive()) continue;
      final version = Uri.decodeComponent(key.substring(prefix.length));
      try {
        await remote.record(accountId, version, acceptedAt);
      } on Exception {
        continue; // Retain the original acceptance time for the next attempt.
      }
      await _enqueue(() async {
        if (isActive() && await _preferences.getString(key) == saved) {
          await _preferences.setString(key, _confirmed);
        }
      });
    }
  }

  /// Erases all versions of this account's receipts for this project only.
  Future<void> removeAccountReceipts(String accountId) => _enqueue(() async {
    final keys = await _preferences.getKeys();
    final matching = keys
        .where((key) => key.startsWith(_prefix(accountId)))
        .toSet();
    if (matching.isNotEmpty) await _preferences.clear(allowList: matching);
  });

  Future<void> _enqueue(Future<void> Function() write) {
    final next = _writes.then((_) => write());
    _writes = next.catchError((Object _) {});
    return next;
  }
}
