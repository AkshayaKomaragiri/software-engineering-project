import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_scope.dart';
import 'auth_gateway.dart';

const deletionConfirmation = 'DELETE';

enum DeletionResult { confirmed, pending, unknown, rejected }

enum DeletionStage { prepared, submitted, confirmed }

class DeletionIntent {
  const DeletionIntent(this.accountId, this.receipt, this.stage);

  final String accountId;
  final String receipt;
  final DeletionStage stage;

  DeletionIntent at(DeletionStage value) =>
      DeletionIntent(accountId, receipt, value);
}

abstract interface class AccountDeletionGateway {
  Account? get currentAccount;
  Future<DeletionResult> deleteAccount({
    required String accountId,
    required String receipt,
    required String password,
    required String confirmation,
  });
  Future<void> restoreDeletionSession(
    String accountId,
    String email,
    String password,
  );
  Future<void> clearDeletedSession(String accountId);
}

abstract interface class DeletionJournal {
  Future<DeletionIntent?> read();
  Future<void> write(DeletionIntent intent);
  Future<void> clear();
}

/// The storage owner supplies a retryable purge of the closed, account-scoped
/// SQLite file and its companion files. Sync and handle closure remain on AccountScope.
typedef PurgeAccountFiles = Future<void> Function(String accountId);

class AccountDeletionController extends ChangeNotifier {
  AccountDeletionController({
    required this.gateway,
    required this.journal,
    required this.checkReceipt,
    required this.clearPrivacyReceipts,
    required this.purgeAccountFiles,
    required DeletionIntent? pending,
    this.enabled = false,
  }) {
    if (pending != null) _pending = pending;
  }

  final AccountDeletionGateway gateway;
  final DeletionJournal journal;
  final Future<DeletionResult> Function(String receipt) checkReceipt;
  final Future<void> Function(String accountId) clearPrivacyReceipts;
  final PurgeAccountFiles? purgeAccountFiles;
  final bool enabled;
  DeletionIntent? _pending;
  Future<void> Function()? _closeResources;
  bool _busy = false;
  String? _message;

  DeletionIntent? get pending => _pending;
  bool get busy => _busy;
  String? get message => _message;
  bool get canStart =>
      enabled && purgeAccountFiles != null && pending == null && !_busy;
  bool get canRecoverIdentity =>
      enabled && purgeAccountFiles != null && gateway.currentAccount == null;
  bool get canSubmit =>
      enabled &&
      purgeAccountFiles != null &&
      pending != null &&
      gateway.currentAccount?.id == pending?.accountId;

  Future<void> start(
    AccountScope scope, {
    required String password,
    required String confirmation,
  }) => _run(() async {
    if (!enabled ||
        purgeAccountFiles == null ||
        _pending != null ||
        !scope.isActive ||
        gateway.currentAccount?.id != scope.account.id ||
        !_hasProof(password, confirmation)) {
      _message =
          'Deletion requires confirmation and the current account password.';
      return;
    }
    await _save(
      DeletionIntent(scope.account.id, _newReceipt(), DeletionStage.prepared),
    );
    _closeResources = scope.close;
    await _submit(password, confirmation);
  });

  Future<void> retry({String? password, String? confirmation}) =>
      _run(() async {
        final intent = _pending;
        if (intent == null) return;
        if (intent.stage == DeletionStage.confirmed) {
          await _finish(intent);
          return;
        }
        if (intent.stage == DeletionStage.submitted &&
            await checkReceipt(intent.receipt) == DeletionResult.confirmed) {
          await _confirm(intent);
          return;
        }
        if (password != null &&
            confirmation != null &&
            _hasProof(password, confirmation)) {
          await _submit(password, confirmation);
          return;
        }
        _message = 'Deletion has not been confirmed. Check again or re-enter your password.';
      });

  Future<void> recoverIdentity(
    String email,
    String password,
    String confirmation,
  ) => _run(() async {
    final intent = _pending;
    if (intent == null ||
        intent.stage == DeletionStage.confirmed ||
        !enabled ||
        purgeAccountFiles == null ||
        !_hasProof(password, confirmation)) {
      return;
    }
    if (intent.stage == DeletionStage.submitted &&
        await checkReceipt(intent.receipt) == DeletionResult.confirmed) {
      await _confirm(intent);
      return;
    }
    if (gateway.currentAccount != null && !canSubmit) return;
    await gateway.restoreDeletionSession(intent.accountId, email, password);
    await _submit(password, confirmation);
  });

  Future<void> cancelBeforeSubmission() => _run(() async {
    if (_pending?.stage != DeletionStage.prepared) return;
    // If closure failed, finish closing before allowing a new scope to open.
    await _closeResources?.call();
    await _clear();
  });

  Future<void> _submit(String password, String confirmation) async {
    final intent = _pending!;
    if (!canSubmit) {
      _message =
          'The original authenticated account is required to submit deletion.';
      return;
    }
    await _closeResources?.call();
    if (!canSubmit) {
      _message =
          'The original authenticated account is required to submit deletion.';
      return;
    }
    final firstRequest = intent.stage == DeletionStage.prepared;
    if (firstRequest) await _save(intent.at(DeletionStage.submitted));
    // The journal write can yield while the SDK changes accounts.
    if (!canSubmit) {
      _message =
          'The original authenticated account is required to submit deletion.';
      return;
    }
    final result = await gateway.deleteAccount(
      accountId: intent.accountId,
      receipt: intent.receipt,
      password: password,
      confirmation: confirmation,
    );
    await _handleResponse(intent, result, firstRequest);
  }

  Future<void> _handleResponse(
    DeletionIntent intent,
    DeletionResult result,
    bool firstRequest,
  ) async {
    if (result == DeletionResult.confirmed) {
      await _confirm(intent);
    } else if (result == DeletionResult.rejected && firstRequest) {
      await _clear();
      _message =
          'Deletion was rejected. Verify your password or try again later.';
    } else {
      _message =
          'Deletion has not been confirmed. Your account remains locked.';
    }
  }

  Future<void> _confirm(DeletionIntent intent) async {
    final confirmed = intent.at(DeletionStage.confirmed);
    await _save(confirmed);
    await _finish(confirmed);
  }

  Future<void> _finish(DeletionIntent intent) async {
    await gateway.clearDeletedSession(intent.accountId);
    final purge = purgeAccountFiles;
    if (purge == null) throw StateError('Account storage cleanup unavailable.');
    await purge(intent.accountId);
    await clearPrivacyReceipts(intent.accountId);
    await _clear();
  }

  Future<void> _save(DeletionIntent value) async {
    await journal.write(value);
    _pending = value;
    notifyListeners();
  }

  Future<void> _clear() async {
    await journal.clear();
    _pending = null;
    _closeResources = null;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      await action();
    } catch (_) {
      _message = 'Deletion could not finish. Retry from this device.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}

bool _hasProof(String password, String confirmation) =>
    password.isNotEmpty && confirmation == deletionConfirmation;

String _newReceipt() {
  final random = Random.secure();
  return List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class DeviceDeletionJournal implements DeletionJournal {
  DeviceDeletionJournal(String project)
    : _key = 'auth.deletion.${Uri.encodeComponent(project)}';

  final String _key;
  final _prefs = SharedPreferencesAsync();

  @override
  Future<DeletionIntent?> read() async {
    final value = await _prefs.getString(_key);
    if (value == null) return null;
    final json = jsonDecode(value) as Map<String, dynamic>;
    return DeletionIntent(
      json['account'] as String,
      json['receipt'] as String,
      DeletionStage.values.byName(json['stage'] as String),
    );
  }

  @override
  Future<void> write(DeletionIntent intent) => _prefs.setString(
    _key,
    jsonEncode({
      'account': intent.accountId,
      'receipt': intent.receipt,
      'stage': intent.stage.name,
    }),
  );

  @override
  Future<void> clear() => _prefs.remove(_key);
}

class SupabaseDeletionEndpoint {
  SupabaseDeletionEndpoint(Uri url, this.publicKey)
    : _endpoint = url.replace(path: '/functions/v1/delete-my-account');

  final Uri _endpoint;
  final String publicKey;

  Future<DeletionResult> submit({
    required String accessToken,
    required String receipt,
    required String password,
    required String confirmation,
  }) => _post({
    'action': 'delete',
    'receipt': receipt,
    'password': password,
    'confirmation': confirmation,
  }, token: accessToken);

  Future<DeletionResult> status(String receipt) =>
      _post({'action': 'status', 'receipt': receipt});

  Future<DeletionResult> _post(
    Map<String, String> body, {
    String? token,
  }) async {
    final response = await http
        .post(
          _endpoint,
          headers: {
            'apikey': publicKey,
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    final value = jsonDecode(response.body) as Map<String, dynamic>;
    return switch ((response.statusCode, value['result'])) {
      (200, 'confirmed') => DeletionResult.confirmed,
      (202, 'pending') => DeletionResult.pending,
      (404, 'unknown') => DeletionResult.unknown,
      (403, 'rejected') || (404, 'disabled') => DeletionResult.rejected,
      _ => throw const AuthFailure(AuthProblem.unavailable),
    };
  }
}
