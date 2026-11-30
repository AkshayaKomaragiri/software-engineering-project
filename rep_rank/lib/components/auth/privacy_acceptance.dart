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

/// Device-local acknowledgement. A second device asks again.
class DevicePrivacyAcceptanceStore implements PrivacyAcceptanceStore {
  DevicePrivacyAcceptanceStore(
    this.project, {
    SharedPreferencesAsync? preferences,
  }) : _preferences = preferences ?? SharedPreferencesAsync();

  final String project;
  final SharedPreferencesAsync _preferences;

  Future<void> _writes = Future.value();

  String _prefix(String accountId) =>
      'privacy.${Uri.encodeComponent(project)}.$accountId.';

  String _key(String accountId, String version) =>
      'privacy.${Uri.encodeComponent(project)}.$accountId.${Uri.encodeComponent(version)}';

  @override
  Future<bool> accepted(String accountId, String policyVersion) async =>
      await _preferences.getBool(_key(accountId, policyVersion)) ?? false;

  @override
  Future<void> accept(String accountId, String policyVersion) => _enqueue(
    () => _preferences.setBool(_key(accountId, policyVersion), true),
  );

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
