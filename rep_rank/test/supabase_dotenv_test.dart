import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/components/auth/load_supabase_config.dart';
import 'package:rep_rank/components/auth/supabase_config.dart';

class _ConfigBundle extends CachingAssetBundle {
  _ConfigBundle(this.content);

  final String content;

  @override
  Future<ByteData> load(String key) async {
    expect(key, 'supabase_public.json');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(content)));
  }
}

void main() {
  const endpoint = 'https://example.test';
  const publicKey = 'sb_publishable_example';

  test('asset output keeps only valid public client settings', () {
    expect(
      SupabaseConfig.publicDefaults({
        'SUPABASE_URL': endpoint,
        'SUPABASE_ANON_KEY': publicKey,
        'SUPABASE_SERVICE_ROLE_KEY': 'sb_secret_example',
        'SUPABASE_AUTH_REDIRECT_URL': 'rep-rank://auth/callback',
      }),
      {'SUPABASE_URL': endpoint, 'SUPABASE_ANON_KEY': publicKey},
    );
  });

  test('privileged keys and credentials embedded in URLs are dropped', () {
    final role = base64Url.encode(utf8.encode('{"role":"service_role"}'));
    for (final key in ['sb_secret_example', 'header.$role.signature']) {
      expect(
        SupabaseConfig.publicDefaults({
          'SUPABASE_URL': 'https://user:password@example.test',
          'SUPABASE_ANON_KEY': key,
        }),
        isEmpty,
      );
    }
  });

  test(
    'startup reads bundled public settings and honors define overrides',
    () async {
      final config = await loadSupabaseConfig(
        bundle: _ConfigBundle(
          jsonEncode({
            'SUPABASE_URL': endpoint,
            'SUPABASE_ANON_KEY': publicKey,
            'SUPABASE_AUTH_REDIRECT_URL': 'rep-rank://auth/callback',
          }),
        ),
      );
      expect(
        config.url,
        Uri.parse(
          const String.fromEnvironment('SUPABASE_URL', defaultValue: endpoint),
        ),
      );
      expect(
        config.clientKey,
        const String.fromEnvironment(
          'SUPABASE_ANON_KEY',
          defaultValue: publicKey,
        ),
      );
      expect(config.redirectUrl, isNull);
    },
  );

  test(
    'invalid bundled configuration fails with a generic message',
    () async {
      await expectLater(
        loadSupabaseConfig(bundle: _ConfigBundle('invalid private content')),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Enter a Supabase URL and a public client key.',
          ),
        ),
      );
    },
    skip:
        const bool.hasEnvironment('SUPABASE_URL') &&
        const bool.hasEnvironment('SUPABASE_ANON_KEY'),
  );

  test('bundled private IPv4 still needs the exact iOS debug host', () {
    const host = '192.168.1.10';
    final defaults = SupabaseConfig.publicDefaults({
      'SUPABASE_URL': 'http://$host:55321',
      'SUPABASE_ANON_KEY': publicKey,
    });
    expect(
      () => SupabaseConfig.fromEnvironment(defaults: defaults),
      throwsFormatException,
    );
    expect(
      SupabaseConfig.fromEnvironment(
        defaults: defaults,
        iosDebugApiHost: host,
      ).url.host,
      host,
    );
  }, skip: const bool.hasEnvironment('SUPABASE_URL'));
}
