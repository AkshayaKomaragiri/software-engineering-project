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
  DevicePrivacyAcceptanceStore(this.project);

  final String project;
  final _preferences = SharedPreferencesAsync();

  String _key(String accountId, String version) =>
      'privacy.${Uri.encodeComponent(project)}.$accountId.${Uri.encodeComponent(version)}';

  @override
  Future<bool> accepted(String accountId, String policyVersion) async =>
      await _preferences.getBool(_key(accountId, policyVersion)) ?? false;

  @override
  Future<void> accept(String accountId, String policyVersion) =>
      _preferences.setBool(_key(accountId, policyVersion), true);
}
