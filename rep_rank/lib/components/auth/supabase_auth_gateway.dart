import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sdk;

import 'account_deletion.dart';
import 'auth_gateway.dart';

class SupabaseAuthGateway implements AuthGateway, AccountDeletionGateway {
  SupabaseAuthGateway(
    this._auth, {
    this.redirectUrl,
    this.recoveryStore,
    this.deletionEndpoint,
    this.sessionStorage,
    bool recoveryPending = false,
  }) {
    if (recoveryPending) _recoveryPending = true;
    _state = _stateForSession(_auth.currentSession);
    _subscription = _auth.onAuthStateChange.listen(
      _onAuthEvent,
      onError: (Object error, StackTrace trace) {
        if (_state.phase == AuthPhase.restoring ||
            (_state.phase == AuthPhase.authenticated &&
                currentAccount == null)) {
          _emit(const AuthState.signedOut());
        }
        _changes.addError(AuthFailure(authProblemFor(error)), trace);
      },
    );
  }

  final sdk.GoTrueClient _auth;
  final String? redirectUrl;
  final RecoveryIntentStore? recoveryStore;
  final SupabaseDeletionEndpoint? deletionEndpoint;
  final sdk.LocalStorage? sessionStorage;
  bool _recoveryPending = false;
  final _changes = StreamController<AuthState>.broadcast();
  late final StreamSubscription<sdk.AuthState> _subscription;
  late AuthState _state;

  @override
  Account? get currentAccount {
    final session = _auth.currentSession;
    final account = _state.account;
    if (session == null ||
        session.isExpired ||
        account?.id != session.user.id) {
      return null;
    }
    return account;
  }

  @override
  Stream<AuthState> get states => Stream.multi((listener) {
    final subscription = _changes.stream.listen(
      listener.add,
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = subscription.cancel;
    listener.add(_state);
  });

  void _emit(AuthState state) {
    _state = state;
    _changes.add(state);
  }

  AuthState _stateForSession(sdk.Session? session) {
    if (session == null) return const AuthState.signedOut();
    if (session.isExpired) return const AuthState.restoring();
    if (_recoveryPending) return const AuthState.recovery();
    return AuthState.authenticated(
      Account(id: session.user.id, email: session.user.email),
    );
  }

  void _onAuthEvent(sdk.AuthState event) {
    final session = _auth.currentSession;
    if (event.session?.accessToken != session?.accessToken) return;
    switch (event.event) {
      case sdk.AuthChangeEvent.passwordRecovery:
        _emit(const AuthState.recovery());
      case sdk.AuthChangeEvent.signedOut:
        _emit(const AuthState.signedOut());
      default:
        if (_state.phase == AuthPhase.recovery) return;
        if (_state.phase == AuthPhase.confirmationPending &&
            event.session == null) {
          return;
        }
        _emit(_stateForSession(event.session));
    }
  }

  @override
  Future<void> register(String email, String password) async {
    _validate(email, password, isNew: true);
    final result = await _perform(
      () => _auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: redirectUrl,
      ),
    );
    if (result.session case final session?) {
      await _acceptPasswordSession(session);
    } else if (_auth.currentSession == null) {
      _emit(const AuthState.confirmationPending());
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    _validate(email, password, isNew: false);
    final result = await _perform(
      () => _auth.signInWithPassword(email: email.trim(), password: password),
    );
    if (result.session case final session?) {
      await _acceptPasswordSession(session);
    }
  }

  Future<void> _acceptPasswordSession(sdk.Session session) async {
    if (!_recoveryPending) return;
    if (_auth.currentSession?.accessToken != session.accessToken) return;
    await _setRecoveryPending(false);
    if (_auth.currentSession?.accessToken == session.accessToken) {
      _emit(_stateForSession(_auth.currentSession));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _perform(() => _auth.signOut(scope: sdk.SignOutScope.local));
    } finally {
      if (_auth.currentSession == null && _recoveryPending) {
        await _setRecoveryPending(false);
      }
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    final problem = emailProblem(email);
    if (problem != null) throw AuthFailure(problem);
    await _setRecoveryPending(true);
    return _perform(
      () => _auth.resetPasswordForEmail(email.trim(), redirectTo: redirectUrl),
    );
  }

  @override
  Future<void> completePasswordRecovery(String password) async {
    final recoveryAccountId = _auth.currentSession?.user.id;
    if (_state.phase != AuthPhase.recovery || recoveryAccountId == null) {
      throw const AuthFailure(AuthProblem.recoveryUnavailable);
    }
    final problem = passwordProblem(password, isNew: true);
    if (problem != null) throw AuthFailure(problem);
    await _perform(
      () => _auth.updateUser(sdk.UserAttributes(password: password)),
    );
    if (_state.phase == AuthPhase.recovery &&
        _auth.currentSession?.user.id == recoveryAccountId) {
      await signOut();
    }
  }

  Future<void> _setRecoveryPending(bool pending) async {
    final store = recoveryStore;
    if (store != null) await _perform(() => store.write(pending));
    _recoveryPending = pending;
  }

  @override
  Future<DeletionResult> deleteAccount({
    required String accountId,
    required String receipt,
    required String password,
    required String confirmation,
  }) async {
    final endpoint = deletionEndpoint;
    final session = _auth.currentSession;
    if (endpoint == null ||
        session == null ||
        currentAccount?.id != accountId) {
      return DeletionResult.rejected;
    }
    return endpoint.submit(
      accessToken: session.accessToken,
      receipt: receipt,
      password: password,
      confirmation: confirmation,
    );
  }

  @override
  Future<void> restoreDeletionSession(
    String accountId,
    String email,
    String password,
  ) async {
    _validate(email, password, isNew: false);
    final existing = _auth.currentSession;
    if (existing != null &&
        !existing.isExpired &&
        existing.user.id != accountId) {
      throw const AuthFailure(AuthProblem.rejected);
    }
    final response = await _perform(
      () => _auth.signInWithPassword(email: email.trim(), password: password),
    );
    final session = response.session;
    if (session == null ||
        _auth.currentSession?.accessToken != session.accessToken) {
      throw const AuthFailure(AuthProblem.rejected);
    }
    if (session.user.id != accountId) {
      await signOut();
      throw const AuthFailure(AuthProblem.rejected);
    }
    await _acceptPasswordSession(session);
    if (_auth.currentSession?.accessToken == session.accessToken) {
      _emit(_stateForSession(session));
    }
  }

  @override
  Future<void> clearDeletedSession(String accountId) async {
    if (_auth.currentSession?.user.id == accountId) {
      try {
        await signOut();
      } on AuthFailure {
        // GoTrue clears local state before attempting remote sign-out.
        if (_auth.currentSession?.user.id == accountId) rethrow;
      }
    }
    final storage = sessionStorage;
    final persisted = await storage?.accessToken();
    if (persisted != null) {
      final session = sdk.Session.fromJson(
        jsonDecode(persisted) as Map<String, dynamic>,
      );
      if (session?.user.id == accountId && _auth.currentSession == null) {
        await storage!.removePersistedSession();
      }
    }
  }

  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }
}

abstract interface class RecoveryIntentStore {
  Future<bool> read();
  Future<void> write(bool pending);
}

/// Stores the intent before requesting a PKCE reset link. If the SDK restores
/// the resulting session after a restart, the gateway still restricts it.
class DeviceRecoveryIntentStore implements RecoveryIntentStore {
  DeviceRecoveryIntentStore(String project)
    : _key = 'auth.recovery.${Uri.encodeComponent(project)}';

  final String _key;
  final _preferences = SharedPreferencesAsync();

  @override
  Future<bool> read() async => await _preferences.getBool(_key) ?? false;

  @override
  Future<void> write(bool pending) => _preferences.setBool(_key, pending);
}

void _validate(String email, String password, {required bool isNew}) {
  final problem =
      emailProblem(email) ?? passwordProblem(password, isNew: isNew);
  if (problem != null) throw AuthFailure(problem);
}

Future<T> _perform<T>(Future<T> Function() operation) async {
  try {
    return await operation();
  } on Exception catch (error) {
    throw AuthFailure(authProblemFor(error));
  }
}

AuthProblem authProblemFor(Object error) {
  if (error is SocketException) return AuthProblem.offline;
  if (error is TimeoutException) return AuthProblem.unavailable;
  if (error is sdk.AuthRetryableFetchException && error.statusCode == null) {
    return AuthProblem.offline;
  }
  if (error is! sdk.AuthException) return AuthProblem.unavailable;
  return _providerAuthProblem(error);
}

AuthProblem _providerAuthProblem(sdk.AuthException error) {
  final status = int.tryParse(error.statusCode ?? '');
  if (status != null && status >= 500) return AuthProblem.unavailable;
  return switch (error.code) {
    'invalid_credentials' => AuthProblem.wrongCredentials,
    'email_not_confirmed' => AuthProblem.emailNotConfirmed,
    'user_already_exists' || 'email_exists' => AuthProblem.duplicateEmail,
    'weak_password' => AuthProblem.rejected,
    _ => AuthProblem.rejected,
  };
}
