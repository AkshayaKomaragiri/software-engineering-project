import 'package:material_ui/material_ui.dart';

import '../../components/auth/auth_gateway.dart';

Widget temporaryAuthScreens(
  BuildContext context,
  AuthGateway gateway,
  AuthPhase phase,
  String? notice,
) => TemporaryAuthScreen(gateway: gateway, phase: phase, notice: notice);

enum _Form { login, register, requestReset }

/// Functional integration UI. Replace via AuthGate.authScreensBuilder.
class TemporaryAuthScreen extends StatefulWidget {
  const TemporaryAuthScreen({
    super.key,
    required this.gateway,
    required this.phase,
    this.notice,
  });

  final AuthGateway gateway;
  final AuthPhase phase;
  final String? notice;

  @override
  State<TemporaryAuthScreen> createState() => _TemporaryAuthScreenState();
}

class _TemporaryAuthScreenState extends State<TemporaryAuthScreen> {
  final _key = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  _Form _mode = _Form.login;
  bool _busy = false;
  String? _message;

  bool get _recovery => widget.phase == AuthPhase.recovery;

  @override
  void didUpdateWidget(TemporaryAuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) {
      _mode = _Form.login;
      _password.clear();
      _message = null;
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _changeMode(_Form mode) {
    _key.currentState?.reset();
    setState(() {
      _mode = mode;
      _password.clear();
      _message = null;
    });
  }

  Future<void> _submit() async {
    if (_busy || !_key.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _request();
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() => _message = error.problem.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request() async {
    final gateway = widget.gateway;
    final email = _email.text.trim();
    if (_recovery) {
      await gateway.completePasswordRecovery(_password.text);
      if (mounted) {
        setState(
          () => _message = 'Password updated. Sign in with your new password.',
        );
      }
      return;
    }
    switch (_mode) {
      case _Form.login:
        await gateway.signIn(email, _password.text);
      case _Form.register:
        await gateway.register(email, _password.text);
      case _Form.requestReset:
        await gateway.resetPassword(email);
        if (mounted) {
          setState(
            () => _message = 'If an account can use this address, check your email for a reset link.',
          );
        }
    }
  }

  String get _title {
    if (_recovery) return 'Set new password';
    return switch (_mode) {
      _Form.login => 'Sign in',
      _Form.register => 'Create account',
      _Form.requestReset => 'Send reset link',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rep Rank')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _key,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.phase == AuthPhase.confirmationPending)
                    const Text(
                      'Check your inbox for a confirmation link, then sign in.',
                    ),
                  if (widget.notice case final notice?) Text(notice),
                  ..._fields(),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_busy ? 'Please wait…' : _title),
                  ),
                  if (_message case final message?) Text(message),
                  ..._links(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _fields() => [
    if (!_recovery)
      TextFormField(
        controller: _email,
        enabled: !_busy,
        decoration: const InputDecoration(labelText: 'Email'),
        keyboardType: TextInputType.emailAddress,
        validator: (value) => emailProblem(value ?? '')?.message,
      ),
    if (_recovery || _mode != _Form.requestReset)
      TextFormField(
        controller: _password,
        enabled: !_busy,
        decoration: InputDecoration(
          labelText: _recovery ? 'New password' : 'Password',
        ),
        obscureText: true,
        validator: (value) => passwordProblem(
          value ?? '',
          isNew: _recovery || _mode == _Form.register,
        )?.message,
        onFieldSubmitted: (_) => _submit(),
      ),
  ];

  List<Widget> _links() {
    if (_recovery) {
      return [TemporarySignOutButton(gateway: widget.gateway, enabled: !_busy)];
    }
    if (_mode != _Form.login) {
      return [
        TextButton(
          onPressed: _busy ? null : () => _changeMode(_Form.login),
          child: const Text('Back to sign in'),
        ),
      ];
    }
    return [
      TextButton(
        onPressed: _busy ? null : () => _changeMode(_Form.register),
        child: const Text('Register'),
      ),
      TextButton(
        onPressed: _busy ? null : () => _changeMode(_Form.requestReset),
        child: const Text('Forgot password?'),
      ),
    ];
  }
}

class TemporaryAccountScreen extends StatelessWidget {
  const TemporaryAccountScreen({
    super.key,
    required this.gateway,
    this.accountAction,
  });
  final Widget? accountAction;
  final AuthGateway gateway;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rep Rank')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Signed in. Workout access is pending the privacy policy.',
          ),
          TemporarySignOutButton(gateway: gateway),
          ?accountAction,
        ],
      ),
    ),
  );
}

class TemporarySignOutButton extends StatefulWidget {
  const TemporarySignOutButton({
    super.key,
    required this.gateway,
    this.enabled = true,
  });
  final AuthGateway gateway;
  final bool enabled;

  @override
  State<TemporarySignOutButton> createState() => _TemporarySignOutButtonState();
}

class _TemporarySignOutButtonState extends State<TemporarySignOutButton> {
  bool _busy = false;
  String? _error;

  Future<void> _signOut() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.gateway.signOut();
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() => _error = error.problem.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextButton(
        onPressed: _busy || !widget.enabled ? null : _signOut,
        child: const Text('Sign out'),
      ),
      if (_error case final error?) Text(error),
    ],
  );
}
