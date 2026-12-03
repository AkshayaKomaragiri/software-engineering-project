import 'dart:convert';
import 'dart:io';

import 'package:rep_rank/components/auth/supabase_config.dart';

/// Validates the local file before passing supported public settings to Flutter.
Future<void> main(List<String> arguments) async {
  if (arguments.isEmpty ||
      !{'run', 'build'}.contains(arguments.first) ||
      arguments.any((arg) => arg.startsWith('--dart-define'))) {
    stderr.writeln(
      'Usage: dart run tool/flutter_with_auth_config.dart run -d windows',
    );
    stderr.writeln(
      '   or: dart run tool/flutter_with_auth_config.dart build windows',
    );
    exitCode = 64;
    return;
  }

  final SupabaseConfig config;
  try {
    final values = readAuthSettings(File('.env').readAsLinesSync());
    config = SupabaseConfig.parse(
      values['SUPABASE_URL'] ?? '',
      values['SUPABASE_ANON_KEY'] ?? '',
      redirectUrl: values['SUPABASE_AUTH_REDIRECT_URL'] ?? '',
    );
  } on FileSystemException {
    stderr.writeln(
      'Copy .env.example to .env and fill in the public client settings.',
    );
    exitCode = 78;
    return;
  } on FormatException {
    stderr.writeln('.env contains missing or invalid public auth settings.');
    exitCode = 78;
    return;
  }

  await _runFlutter(arguments, config);
}

Future<void> _runFlutter(List<String> arguments, SupabaseConfig config) async {
  final directory = Directory.systemTemp.createTempSync('rep_rank_config_');
  final definitions = File.fromUri(directory.uri.resolve('public.json'));
  try {
    definitions.writeAsStringSync(
      jsonEncode({
        'SUPABASE_URL': config.url.toString(),
        'SUPABASE_ANON_KEY': config.clientKey,
        'SUPABASE_AUTH_REDIRECT_URL': ?config.redirectUrl,
      }),
    );
    final flutter = await Process.start(
      Platform.isWindows ? 'flutter.bat' : 'flutter',
      [...arguments, '--dart-define-from-file=${definitions.path}'],
      mode: ProcessStartMode.inheritStdio,
    );
    exitCode = await flutter.exitCode;
  } on ProcessException {
    stderr.writeln('Flutter could not start. Verify Flutter is on PATH.');
    exitCode = 69;
  } finally {
    if (definitions.existsSync()) definitions.deleteSync();
    directory.deleteSync();
  }
}

Map<String, String> readAuthSettings(List<String> lines) {
  final settings = <String, String>{};
  for (final rawLine in lines) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final split = line.indexOf('=');
    if (split < 1) throw const FormatException();
    final key = line.substring(0, split).trim();
    if (settings.containsKey(key)) throw const FormatException();
    settings[key] = line.substring(split + 1).trim();
  }
  return settings;
}
