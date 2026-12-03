import 'package:rep_rank/components/auth/privacy_acceptance.dart';

/// Widget harness input. No fixture policy or receipt is compiled into the app.
PrivacyPolicy fixturePolicy(String version) =>
    PrivacyPolicy(version: version, text: 'Fixture policy');

class MemoryAcceptance implements PrivacyAcceptanceStore {
  final records = <(String, String)>{};
  bool fail = false;

  @override
  Future<void> accept(String id, String version) async {
    if (fail) throw Exception('Fixture write failure');
    records.add((id, version));
  }

  @override
  Future<bool> accepted(String id, String version) async =>
      records.contains((id, version));
}
