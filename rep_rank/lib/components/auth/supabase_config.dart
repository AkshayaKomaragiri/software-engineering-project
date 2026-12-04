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

  factory SupabaseConfig.fromEnvironment({
    String iosDebugApiHost = '',
    Map<String, String> defaults = const {},
  }) => SupabaseConfig.parse(
    _urlOverride ?? defaults['SUPABASE_URL'] ?? '',
    _keyOverride ?? defaults['SUPABASE_ANON_KEY'] ?? '',
    redirectUrl: const String.fromEnvironment('SUPABASE_AUTH_REDIRECT_URL'),
    iosDebugApiHost: iosDebugApiHost,
  );

  static const _urlOverride = bool.hasEnvironment('SUPABASE_URL')
      ? String.fromEnvironment('SUPABASE_URL')
      : null;
  static const _keyOverride = bool.hasEnvironment('SUPABASE_ANON_KEY')
      ? String.fromEnvironment('SUPABASE_ANON_KEY')
      : null;

  /// Select only public client settings for the Flutter asset bundle.
  static Map<String, String> publicDefaults(Map<String, String> settings) {
    final endpoint = Uri.tryParse(settings['SUPABASE_URL']?.trim() ?? '');
    final key = settings['SUPABASE_ANON_KEY']?.trim() ?? '';
    return {
      // Allow private IPv4 candidates through to the runtime iOS debug check.
      if (endpoint != null && _isEndpoint(endpoint, endpoint.host))
        'SUPABASE_URL': endpoint.toString(),
      if (_isClientKey(key)) 'SUPABASE_ANON_KEY': key,
    };
  }

  factory SupabaseConfig.parse(
    String url,
    String key, {
    String redirectUrl = '',
    String iosDebugApiHost = '',
  }) {
    final endpoint = Uri.tryParse(url.trim());
    final clientKey = key.trim();
    if (endpoint == null ||
        !_isEndpoint(endpoint, iosDebugApiHost) ||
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

bool _isEndpoint(Uri uri, String iosDebugApiHost) {
  return _hasSupportedEndpointScheme(uri, iosDebugApiHost) &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      !uri.hasQuery &&
      !uri.hasFragment &&
      (uri.path.isEmpty || uri.path == '/');
}

bool _hasSupportedEndpointScheme(Uri uri, String iosDebugApiHost) {
  const localHosts = {'localhost', '127.0.0.1', '::1', '10.0.2.2'};
  return uri.scheme == 'https' ||
      (uri.scheme == 'http' &&
          (localHosts.contains(uri.host) ||
              (uri.host == iosDebugApiHost && _isPrivateIpv4(uri.host))));
}

bool _isPrivateIpv4(String host) {
  final octets = host.split('.');
  if (octets.length != 4 ||
      octets.any(
        (octet) => !RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(octet),
      )) {
    return false;
  }
  final bytes = octets.map(int.parse).toList();
  return bytes.every((byte) => byte <= 255) &&
      (bytes[0] == 10 ||
          (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) ||
          (bytes[0] == 192 && bytes[1] == 168));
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
