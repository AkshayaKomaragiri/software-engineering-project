import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../ui/screens/temporary_auth_screens.dart';
import 'account_deletion.dart';
import 'account_deletion_view.dart';
import 'account_scope.dart';
import 'auth_gateway.dart';
import 'privacy_acceptance.dart';

typedef AuthScreensBuilder = Widget Function(
  BuildContext context,
  AuthGateway gateway,
  AuthPhase phase,
  String? notice,
);

typedef AuthenticatedHomeBuilder = Widget Function(
  BuildContext context,
  AccountScope scope,
  AuthGateway gateway,
);

typedef RestrictedAccountBuilder = Widget Function(
  BuildContext context,
  AccountScope scope,
  AuthGateway gateway,
  Widget? accountAction,
);

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.gateway,
    required this.privacyStore,
    required this.homeBuilder,
    this.policy,
    this.deletion,
    this.authScreensBuilder = temporaryAuthScreens,
    this.restrictedAccountBuilder,
  });

  final AuthGateway gateway;
  final PrivacyAcceptanceStore privacyStore;
  final PrivacyPolicy? policy;
  final AccountDeletionController? deletion;
  final AuthenticatedHomeBuilder homeBuilder;
  final AuthScreensBuilder authScreensBuilder;
  final RestrictedAccountBuilder? restrictedAccountBuilder;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _subscription;
  AuthState _state = const AuthState.restoring();
  AccountScope? _scope;
  AccountScope? _closing;
  bool _closeFailed = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _subscription = widget.gateway.states.listen(
      _onState,
      onError: (Object error) {
        if (!mounted) return;
        // A work subtree is only retained if the gateway still has an account.
        final account = widget.gateway.currentAccount;
        if (account == null &&
            (_state.phase == AuthPhase.authenticated ||
                _state.phase == AuthPhase.restoring)) {
          _onState(const AuthState.signedOut());
        }
        setState(() {
          _notice = error is AuthFailure
              ? error.problem.message
              : AuthProblem.unavailable.message;
        });
      },
    );
  }

  void _onState(AuthState state) {
    if (!mounted) return;
    final scope = _scope;
    setState(() {
      _state = state;
      _notice = null;
      if (scope != null && scope.account.id != state.account?.id) {
        _scope = null;
        _closing = scope;
      }
      _openScope();
    });
    if (scope != null && _closing == scope) unawaited(_closeScope(scope));
  }

  void _openScope() {
    final account = _state.account;
    if (account != null &&
        _closing == null &&
        widget.deletion?.pending == null &&
        widget.gateway.currentAccount?.id == account.id) {
      if (_scope?.isActive != true) _scope = AccountScope(account);
    }
  }

  Future<void> _closeScope(AccountScope scope) async {
    try {
      await scope.close();
    } catch (_) {
      if (mounted) setState(() => _closeFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _closing = null;
      _openScope();
    });
  }

  void _retryCleanup() {
    final scope = _closing!;
    setState(() => _closeFailed = false);
    unawaited(_closeScope(scope));
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    final scope = _scope;
    if (scope != null) unawaited(scope.close().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deletion = widget.deletion;
    if (deletion == null) return _buildAuth(context);
    return ListenableBuilder(
      listenable: deletion,
      builder: (context, _) {
        if (deletion.pending != null) {
          return PendingAccountDeletionScreen(controller: deletion);
        }
        _openScope();
        return _buildAuth(context);
      },
    );
  }

  Widget _buildAuth(BuildContext context) {
    if (_closeFailed) {
      return Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: _retryCleanup,
            child: const Text('Could not close the previous account. Retry'),
          ),
        ),
      );
    }
    if (_closing != null || _state.phase == AuthPhase.restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final scope = _scope;
    if (scope == null || !scope.isActive) {
      return widget.authScreensBuilder(
        context,
        widget.gateway,
        _state.phase,
        _notice,
      );
    }
    final policy = widget.policy;
    if (policy == null) {
      return _buildRestrictedAccount(context, scope);
    }
    return _PrivacyGate(
      key: ValueKey((scope, policy.version)),
      scope: scope,
      store: widget.privacyStore,
      policy: policy,
      gateway: widget.gateway,
      homeBuilder: (context) =>
          widget.homeBuilder(context, scope, widget.gateway),
    );
  }

  Widget _buildRestrictedAccount(BuildContext context, AccountScope scope) {
    final deletion = widget.deletion;
    final accountAction =
        deletion != null &&
            deletion.enabled &&
            deletion.purgeAccountFiles != null
        ? AccountDeletionButton(controller: deletion, scope: scope)
        : null;
    final builder = widget.restrictedAccountBuilder;
    if (builder != null) {
      return KeyedSubtree(
        key: ObjectKey(scope),
        child: builder(context, scope, widget.gateway, accountAction),
      );
    }
    return TemporaryAccountScreen(
      gateway: widget.gateway,
      accountAction: accountAction,
    );
  }
}

class _PrivacyGate extends StatefulWidget {
  const _PrivacyGate({
    super.key,
    required this.scope,
    required this.store,
    required this.policy,
    required this.gateway,
    required this.homeBuilder,
  });

  final AccountScope scope;
  String get accountId => scope.account.id;
  final PrivacyAcceptanceStore store;
  final PrivacyPolicy policy;
  final AuthGateway gateway;
  final WidgetBuilder homeBuilder;

  @override
  State<_PrivacyGate> createState() => _PrivacyGateState();
}

class _PrivacyGateState extends State<_PrivacyGate> {
  final _privateNavigator = GlobalKey<NavigatorState>();
  bool? _accepted;
  bool _busy = false;
  String? _error;
  Timer? _receiptRetry;
  bool _syncingReceipts = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    final store = widget.store;
    if (store is DevicePrivacyAcceptanceStore && store.cloud != null) {
      unawaited(_syncReceipts());
      _receiptRetry = Timer.periodic(
        const Duration(seconds: 30),
        (_) => unawaited(_syncReceipts()),
      );
    }
  }

  @override
  void dispose() {
    _receiptRetry?.cancel();
    super.dispose();
  }

  bool _receiptAccountActive() =>
      mounted &&
      widget.scope.isActive &&
      widget.gateway.currentAccount?.id == widget.accountId;

  Future<void> _syncReceipts() async {
    final store = widget.store;
    if (_syncingReceipts || store is! DevicePrivacyAcceptanceStore) return;
    _syncingReceipts = true;
    try {
      await store.syncPending(widget.accountId, _receiptAccountActive);
    } on Exception {
      // The local receipt remains queued if device storage is unavailable.
    } finally {
      _syncingReceipts = false;
    }
  }

  Future<void> _load() => _run(
    () => widget.store.accepted(widget.accountId, widget.policy.version),
  );

  Future<void> _accept() => _run(() async {
    await widget.store.accept(widget.accountId, widget.policy.version);
    unawaited(_syncReceipts());
    return true;
  });

  Future<void> _run(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final accepted = await action();
      if (mounted) setState(() => _accepted = accepted);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Could not save or load privacy acceptance. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_accepted == true) {
      // Keep private routes scoped to this account and handle system Back here.
      return NavigatorPopHandler<Object?>(
        onPopWithResult: (result) =>
            unawaited(_privateNavigator.currentState?.maybePop(result)),
        child: Navigator(
          key: _privateNavigator,
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: widget.homeBuilder),
        ),
      );
    }
    if (_accepted == null && _error == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy policy')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SelectableText(widget.policy.text),
          if (_error case final error?) Text(error),
          FilledButton(
            onPressed: _busy ? null : (_accepted == null ? _load : _accept),
            child: Text(_accepted == null ? 'Retry' : 'Accept privacy policy'),
          ),
          TemporarySignOutButton(gateway: widget.gateway),
        ],
      ),
    );
  }
}
