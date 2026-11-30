import '../../domain/models.dart';

export '../../domain/models.dart' show Account;

abstract interface class AuthGateway {
  Account? get currentAccount;
  Stream<AuthState> get states;
  Future<void> register(String email, String password);
  Future<void> signIn(String email, String password);
  Future<void> signOut();
  Future<void> resetPassword(String email);
  Future<void> completePasswordRecovery(String password);
}

enum AuthPhase {
  restoring,
  signedOut,
  confirmationPending,
  authenticated,
  recovery,
}

class AuthState {
  const AuthState.restoring() : this._(AuthPhase.restoring);
  const AuthState.signedOut() : this._(AuthPhase.signedOut);
  const AuthState.confirmationPending() : this._(AuthPhase.confirmationPending);
  const AuthState.authenticated(Account account)
    : this._(AuthPhase.authenticated, account);
  const AuthState.recovery() : this._(AuthPhase.recovery);
  const AuthState._(this.phase, [this.account]);

  final AuthPhase phase;
  final Account? account;
}

enum AuthProblem {
  invalidEmail('Enter a valid email address.'),
  missingPassword('Enter your password.'),
  shortPassword('Use at least 8 characters.'),
  wrongCredentials('The email or password is incorrect.'),
  offline('A connection is needed. Check your network and try again.'),
  unavailable('Authentication is unavailable right now. Try again.'),
  emailNotConfirmed('Confirm your email before signing in.'),
  duplicateEmail(
    'Unable to register with this email. Try signing in or resetting your password.',
  ),
  recoveryUnavailable('Open a valid password reset link to continue.'),
  rejected(
    'The request could not be completed. Check your details and try again.',
  );

  const AuthProblem(this.message);
  final String message;
}

class AuthFailure implements Exception {
  const AuthFailure(this.problem);
  final AuthProblem problem;
}

AuthProblem? emailProblem(String email) {
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.trim())
      ? null
      : AuthProblem.invalidEmail;
}

AuthProblem? passwordProblem(String password, {required bool isNew}) {
  if (password.isEmpty) return AuthProblem.missingPassword;
  if (isNew && password.runes.length < 8) return AuthProblem.shortPassword;
  return null;
}
