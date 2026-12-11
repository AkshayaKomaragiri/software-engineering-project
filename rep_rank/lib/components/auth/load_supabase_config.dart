import 'dart:convert';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';

import 'supabase_config.dart';

Future<SupabaseConfig> loadSupabaseConfig({
  String iosDebugApiHost = '',
  AssetBundle? bundle,
}) async {
  final defaults = await _readPublicDefaults(bundle ?? rootBundle);
  return SupabaseConfig.fromEnvironment(
    defaults: defaults,
    iosDebugApiHost: iosDebugApiHost,
  );
}

Future<Map<String, String>> _readPublicDefaults(AssetBundle bundle) async {
  try {
    final data = jsonDecode(await bundle.loadString('supabase_public.json'));
    if (data is! Map<String, dynamic>) return const {};
    return {
      for (final entry in data.entries)
        if (entry.value is String) entry.key: entry.value as String,
    };
  } on FlutterError {
    return const {};
  } on FormatException {
    return const {};
  }
}
