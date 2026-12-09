import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Uses the same Windows preferences backend as the rest of Rep Rank.
/// Keep the legacy on-disk key names so existing sessions still restore.
class WindowsAuthStorage extends LocalStorage implements GotrueAsyncStorage {
  WindowsAuthStorage(this._sessionKey, {SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final String _sessionKey;
  final SharedPreferencesAsync _preferences;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<String?> accessToken() => getItem(key: _sessionKey);

  @override
  Future<void> removePersistedSession() => removeItem(key: _sessionKey);

  @override
  Future<void> persistSession(String session) =>
      setItem(key: _sessionKey, value: session);

  @override
  Future<String?> getItem({required String key}) =>
      _preferences.getString('flutter.$key');

  @override
  Future<void> removeItem({required String key}) =>
      _preferences.remove('flutter.$key');

  @override
  Future<void> setItem({required String key, required String value}) =>
      _preferences.setString('flutter.$key', value);
}
