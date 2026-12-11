import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/main.dart' as application;

void main() {
  testWidgets(
    'ADR-03 T-AUTH-23: missing configuration stops provider startup',
    (tester) async {
      rootBundle.evict('supabase_public.json');
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (_) async => null,
      );
      await application.main();
      await tester.pumpAndSettle();
      expect(find.textContaining('Configure the Supabase URL'), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);
    },
  );
}
