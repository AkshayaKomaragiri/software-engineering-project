import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'privacy_acceptance.dart';

class SupabasePrivacyReceipts implements PrivacyReceiptCloud {
  const SupabasePrivacyReceipts(this._client);

  static const _documentType = 'privacy_policy';
  static const _timeout = Duration(seconds: 5);
  final SupabaseClient _client;

  @override
  Future<bool> contains(String accountId, String version) async {
    _requireAccount(accountId);
    final row = await _client
        .from('legal_table')
        .select('id')
        .eq('user_id', accountId)
        .eq('document_type', _documentType)
        .eq('document_version', version)
        .maybeSingle()
        .timeout(_timeout);
    _requireAccount(accountId);
    return row != null;
  }

  @override
  Future<void> record(
    String accountId,
    String version,
    DateTime acceptedAt,
  ) async {
    _requireAccount(accountId);
    try {
      await _client
          .from('legal_table')
          .upsert(
            {
              'id': _newUuid(),
              'user_id': accountId,
              'document_type': _documentType,
              'document_version': version,
              'accepted_at': acceptedAt.toUtc().toIso8601String(),
            },
            onConflict: 'user_id,document_type,document_version',
            ignoreDuplicates: true,
          )
          .timeout(_timeout);
    } on PostgrestException catch (error) {
      if (kDebugMode) {
        debugPrint(
          'Privacy receipt upload failed (Supabase code ${error.code}).',
        );
      }
      rethrow;
    }
  }

  void _requireAccount(String accountId) {
    final session = _client.auth.currentSession;
    if (session == null || session.isExpired || session.user.id != accountId) {
      throw const AuthException('The receipt account session is unavailable.');
    }
  }
}

String _newUuid() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
