import 'package:material_ui/material_ui.dart';

import '../../components/auth/auth_gateway.dart';
import '../../theme/rep_rank_theme.dart';
import '../widgets/rep_rank_mark.dart';

Widget repRankAuthScreens(
  BuildContext context,
  AuthGateway gateway,
  AuthPhase phase,
  String? notice,
) => RepRankAuthScreen(gateway: gateway, phase: phase, notice: notice);

enum _FormMode { login, register, requestReset }

enum _AuthAction { login, register, requestReset, recover, cancelRecovery }

class RepRankAuthScreen extends StatefulWidget {
  const RepRankAuthScreen({
    super.key,
    required this.gateway,
    required this.phase,
    this.notice,
  });

  final AuthGateway gateway;
  final AuthPhase phase;
  final String? notice;

  @override
  State<RepRankAuthScreen> createState() => _RepRankAuthScreenState();
}

class _RepRankAuthScreenState extends State<RepRankAuthScreen> {
  var _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  _FormMode _mode = _FormMode.login;
  _AuthAction? _pendingAction;
  int _requestVersion = 0;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _message;

  bool get _recovery => widget.phase == AuthPhase.recovery;
  bool get _newPassword => _recovery || _mode == _FormMode.register;

  @override
  void didUpdateWidget(RepRankAuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase == widget.phase &&
        identical(oldWidget.gateway, widget.gateway)) {
      return;
    }
    final recovered =
        oldWidget.phase == AuthPhase.recovery &&
        widget.phase == AuthPhase.signedOut &&
        _pendingAction == _AuthAction.recover;
    _requestVersion++;
    _busy = false;
    _pendingAction = null;
    _mode = _FormMode.login;
    _formKey = GlobalKey<FormState>();
    _password.clear();
    _confirmation.clear();
    _hidePassword = true;
    _error = null;
    _message = recovered ? _passwordUpdated : null;
    if (!identical(oldWidget.gateway, widget.gateway)) _email.clear();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  static const _passwordUpdated =
      'Password updated. Sign in with your new password.';

  _AuthAction get _action {
    if (_recovery) return _AuthAction.recover;
    return switch (_mode) {
      _FormMode.login => _AuthAction.login,
      _FormMode.register => _AuthAction.register,
      _FormMode.requestReset => _AuthAction.requestReset,
    };
  }

  String get _title {
    if (_recovery) return 'Set new password';
    return switch (_mode) {
      _FormMode.login => 'Welcome back',
      _FormMode.register => 'Create an account',
      _FormMode.requestReset => 'Reset password',
    };
  }

  String? get _description {
    if (_recovery) return 'Choose a new password for your Rep Rank account.';
    return switch (_mode) {
      _FormMode.login || _FormMode.register => null,
      _FormMode.requestReset =>
        'We’ll send a password reset link to your email.',
    };
  }

  String get _submitLabel => switch (_action) {
    _AuthAction.login => 'Sign in',
    _AuthAction.register => 'Create account',
    _AuthAction.requestReset => 'Send reset link',
    _AuthAction.recover => 'Update password',
    _AuthAction.cancelRecovery => 'Back to sign in',
  };

  String get _submitKey => switch (_action) {
    _AuthAction.login => 'sign-in',
    _AuthAction.register => 'create-account',
    _AuthAction.requestReset => 'send-reset-email',
    _AuthAction.recover => 'update-password',
    _AuthAction.cancelRecovery => 'cancel-recovery',
  };

  void _changeMode(_FormMode mode) {
    if (_busy) return;
    setState(() {
      _mode = mode;
      _formKey = GlobalKey<FormState>();
      _password.clear();
      _confirmation.clear();
      _hidePassword = true;
      _error = null;
      _message = null;
    });
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    await _run(_action);
  }

  Future<void> _run(_AuthAction action) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final version = ++_requestVersion;
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _busy = true;
      _pendingAction = action;
      _error = null;
      _message = null;
    });
    try {
      await _request(action, email, password);
      if (!mounted || version != _requestVersion) return;
      setState(() => _message = _successMessage(action));
    } catch (error) {
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _error = error is AuthFailure
            ? error.problem.message
            : AuthProblem.unavailable.message;
      });
    } finally {
      if (mounted && version == _requestVersion) {
        setState(() {
          _busy = false;
          _pendingAction = null;
        });
      }
    }
  }

  Future<void> _request(_AuthAction action, String email, String password) =>
      switch (action) {
        _AuthAction.login => widget.gateway.signIn(email, password),
        _AuthAction.register => widget.gateway.register(email, password),
        _AuthAction.requestReset => widget.gateway.resetPassword(email),
        _AuthAction.recover => widget.gateway.completePasswordRecovery(
          password,
        ),
        _AuthAction.cancelRecovery => widget.gateway.signOut(),
      };

  String? _successMessage(_AuthAction action) => switch (action) {
    _AuthAction.requestReset =>
      'If an account can use this address, check your email for a reset link.',
    _AuthAction.register when widget.gateway.currentAccount == null =>
      'Check your inbox for a confirmation link, then sign in.',
    _AuthAction.recover => _passwordUpdated,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    if (widget.phase == AuthPhase.restoring ||
        widget.phase == AuthPhase.authenticated) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const RepRankMark(large: true),
                      const SizedBox(width: 10),
                      Text(
                        'REP RANK',
                        style: text.titleMedium?.copyWith(
                          color: RepRankPalette.of(context).ink,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  Text(
                    _title,
                    style: text.headlineLarge?.copyWith(
                      color: RepRankPalette.of(context).ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_description case final description?) ...[
                    const SizedBox(height: 8),
                    Text(description, style: text.bodyLarge),
                  ],
                  const SizedBox(height: 28),
                  if (widget.phase == AuthPhase.confirmationPending) ...[
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        'Check your inbox for a confirmation link, then sign in.',
                        key: Key('confirmation-notice'),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _accountForm(),
                  const SizedBox(height: 16),
                  _modeActions(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountForm() => Material(
    color: RepRankPalette.of(context).surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: RepRankPalette.of(context).border),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_recovery) _emailField(),
              if (_recovery || _mode != _FormMode.requestReset) ...[
                if (!_recovery) const SizedBox(height: 20),
                _passwordField(),
              ],
              if (_recovery) ...[
                const SizedBox(height: 20),
                _confirmationField(),
              ],
              if (_error ?? widget.notice case final error?)
                _feedback(error, isError: true),
              if (_message case final message?) _feedback(message),
              const SizedBox(height: 24),
              _submitButton(),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _emailField() => TextFormField(
    key: const Key('email'),
    controller: _email,
    enabled: !_busy,
    keyboardType: TextInputType.emailAddress,
    textInputAction: _mode == _FormMode.requestReset
        ? TextInputAction.done
        : TextInputAction.next,
    autofillHints: const [AutofillHints.email],
    autocorrect: false,
    decoration: const InputDecoration(
      labelText: 'Email address',
      hintText: 'you@example.com',
    ),
    validator: (value) => emailProblem(value ?? '')?.message,
    onFieldSubmitted: _mode == _FormMode.requestReset ? (_) => _submit() : null,
  );

  Widget _passwordField() => TextFormField(
    key: const Key('password'),
    controller: _password,
    enabled: !_busy,
    obscureText: _hidePassword,
    textInputAction: _recovery ? TextInputAction.next : TextInputAction.done,
    autofillHints: [
      _newPassword ? AutofillHints.newPassword : AutofillHints.password,
    ],
    autocorrect: false,
    enableSuggestions: false,
    decoration: InputDecoration(
      labelText: _recovery ? 'New password' : 'Password',
      helperText: _newPassword ? 'At least 8 characters' : null,
      suffixIcon: IconButton(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        tooltip: _hidePassword ? 'Show password' : 'Hide password',
        onPressed: _busy
            ? null
            : () => setState(() => _hidePassword = !_hidePassword),
        icon: Icon(
          _hidePassword
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
        ),
      ),
    ),
    validator: (value) =>
        passwordProblem(value ?? '', isNew: _newPassword)?.message,
    onFieldSubmitted: _recovery ? null : (_) => _submit(),
  );

  Widget _confirmationField() => TextFormField(
    key: const Key('confirm-password'),
    controller: _confirmation,
    enabled: !_busy,
    obscureText: _hidePassword,
    textInputAction: TextInputAction.done,
    autofillHints: const [AutofillHints.newPassword],
    autocorrect: false,
    enableSuggestions: false,
    decoration: const InputDecoration(labelText: 'Confirm new password'),
    validator: (value) => value == _password.text
        ? null
        : 'Enter the same password in both fields.',
    onFieldSubmitted: (_) => _submit(),
  );

  Widget _submitButton() => FilledButton(
    key: Key(_submitKey),
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
    onPressed: _busy ? null : _submit,
    child: _busy
        ? const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 10),
              Text('Please wait…'),
            ],
          )
        : Text(_submitLabel),
  );

  Widget _feedback(String message, {bool isError = false}) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        key: isError ? const Key('auth-feedback') : const Key('auth-message'),
        style: TextStyle(
          color: isError
              ? RepRankPalette.of(context).error
              : RepRankPalette.of(context).ink,
        ),
      ),
    ),
  );

  Widget _modeActions() {
    final style = TextButton.styleFrom(minimumSize: const Size(48, 48));
    if (_recovery) {
      return TextButton(
        key: const Key('cancel-recovery'),
        style: style,
        onPressed: _busy ? null : () => _run(_AuthAction.cancelRecovery),
        child: const Text('Back to sign in'),
      );
    }
    if (_mode != _FormMode.login) {
      return TextButton(
        key: const Key('back-to-sign-in'),
        style: style,
        onPressed: _busy ? null : () => _changeMode(_FormMode.login),
        child: const Text('Back to sign in'),
      );
    }
    return Column(
      children: [
        TextButton(
          key: const Key('reset-password-mode'),
          style: style,
          onPressed: _busy ? null : () => _changeMode(_FormMode.requestReset),
          child: const Text('Forgot password?'),
        ),
        TextButton(
          key: const Key('create-account-mode'),
          style: style,
          onPressed: _busy ? null : () => _changeMode(_FormMode.register),
          child: const Text('New here? Create an account'),
        ),
      ],
    );
  }
}
