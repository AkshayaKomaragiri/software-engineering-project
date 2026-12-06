import 'dart:convert';
import 'dart:io';

import 'package:rep_rank/components/auth/supabase_config.dart';

import '../tool/flutter_with_auth_config.dart' show readAuthSettings;

void main(List<String> arguments) {
  const outputFlag = '--output=';
  final output = arguments.singleWhere((arg) => arg.startsWith(outputFlag));
  final path = output.substring(outputFlag.length);
  File(path).writeAsStringSync(jsonEncode(_loadPublicSettings()));
  // Use relative paths so the dependency file works across host platforms.
  File('$path.d').writeAsStringSync(
    'supabase_public.json: .env '
    'bin/bundle_auth_config.dart tool/flutter_with_auth_config.dart '
    'lib/components/auth/supabase_config.dart',
  );
}

Map<String, String> _loadPublicSettings() {
  try {
    final settings = readAuthSettings(File('.env').readAsLinesSync());
    return SupabaseConfig.publicDefaults(settings);
  } on FileSystemException {
    return const {};
  } on FormatException {
    return const {};
  }
}
