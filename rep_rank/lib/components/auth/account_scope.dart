import 'auth_gateway.dart';

typedef AccountCleanup = Future<void> Function();

/// Register cleanup before starting account-specific work. Async results must
/// check [isActive] before being applied to UI or written on behalf of this scope.
class AccountScope {
  AccountScope(this.account);

  final Account account;
  final _cleanup = <AccountCleanup>[];
  bool _isActive = true;
  Future<void>? _closing;

  bool get isActive => _isActive;

  /// Register SQLite before sync so reverse-order cleanup stops sync first.
  /// Callbacks must be safe to retry after a failure.
  void onClose(AccountCleanup callback) {
    if (!_isActive) throw StateError('The account scope is closed.');
    _cleanup.add(callback);
  }

  Future<void> close() => _closing ??= _drain().whenComplete(() {
    _closing = null;
  });

  Future<void> _drain() async {
    _isActive = false;
    while (_cleanup.isNotEmpty) {
      await _cleanup.last();
      _cleanup.removeLast();
    }
  }
}
