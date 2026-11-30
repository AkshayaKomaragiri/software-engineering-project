import 'dart:convert';

class SupabaseConfig {
  const SupabaseConfig._(this.url, this.clientKey, this.redirectUrl);

  final Uri url;
  final String clientKey;
  final String? redirectUrl;

  bool matchesCallback(Uri incoming) {
    final callback = redirectUrl;
    if (callback == null) return false;
    final expected = Uri.parse(callback);
    return incoming.scheme == expected.scheme &&
        incoming.authority == expected.authority &&
        incoming.path == expected.path;
  }

  factory SupabaseConfig.fromEnvironment() => SupabaseConfig.parse(
    const String.fromEnvironment('SUPABASE_URL'),
    const String.fromEnvironment('SUPABASE_ANON_KEY'),
    redirectUrl: const String.fromEnvironment('SUPABASE_AUTH_REDIRECT_URL'),
  );

  factory SupabaseConfig.parse(
    String url,
    String key, {
    String redirectUrl = '',
  }) {
    final endpoint = Uri.tryParse(url.trim());
    final clientKey = key.trim();
    if (endpoint == null ||
        !_isEndpoint(endpoint) ||
        !_isClientKey(clientKey)) {
      throw const FormatException(
        'Enter a Supabase URL and a public client key.',
      );
    }
    final redirect = redirectUrl.trim();
    if (redirect.isNotEmpty && !_isCallback(Uri.tryParse(redirect))) {
      throw const FormatException('Enter a valid authentication callback URL.');
    }
    return SupabaseConfig._(
      endpoint,
      clientKey,
      redirect.isEmpty ? null : redirect,
    );
  }
}

bool _isCallback(Uri? uri) =>
    uri != null &&
    uri.hasScheme &&
    uri.hasAuthority &&
    uri.host.isNotEmpty &&
    uri.userInfo.isEmpty &&
    !uri.hasFragment &&
    !uri.hasQuery;

bool _isEndpoint(Uri uri) {
  const localHosts = {'localhost', '127.0.0.1', '::1', '10.0.2.2'};
  final supportedScheme =
      uri.scheme == 'https' ||
      (uri.scheme == 'http' && localHosts.contains(uri.host));
  return supportedScheme &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      !uri.hasQuery &&
      !uri.hasFragment &&
      (uri.path.isEmpty || uri.path == '/');
}

bool _isClientKey(String key) {
  if (RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(key)) return true;
  final parts = key.split('.');
  if (parts.length != 3 || parts.any((part) => part.isEmpty)) return false;
  try {
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    return claims is Map<String, dynamic> && claims['role'] == 'anon';
  } on FormatException {
    return false;
  }
}
