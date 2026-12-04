import 'package:material_ui/material_ui.dart';

import '../../components/auth/auth_gateway.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.account,
    required this.gateway,
    this.awaitingPrivacyPolicy = false,
    this.notice,
    this.syncSettings,
    this.weeklyGoalSettings,
    this.accountAction,
  });

  final Account account;
  final AuthGateway gateway;
  final bool awaitingPrivacyPolicy;
  final String? notice;
  final Widget? syncSettings;
  final Widget? weeklyGoalSettings;
  final Widget? accountAction;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _signingOut = false;
  String? _signOutError;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() {
      _signingOut = true;
      _signOutError = null;
    });
    try {
      await widget.gateway.signOut();
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _signOutError = failure.problem.message);
    } on Exception {
      if (mounted) {
        setState(() => _signOutError = 'Could not sign out. Try again.');
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card.outlined(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.account_circle_outlined, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.account.email ?? 'Signed in',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (widget.awaitingPrivacyPolicy)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text(
                      'Workout access will open when the privacy policy is available.',
                      key: Key('awaiting-privacy-policy'),
                    ),
                  )
                else ...[
                  if (widget.syncSettings case final settings?) ...[
                    const SizedBox(height: 24),
                    settings,
                  ],
                  if (widget.weeklyGoalSettings case final settings?) ...[
                    const SizedBox(height: 24),
                    settings,
                  ],
                ],
                if (widget.notice case final notice?) ...[
                  const SizedBox(height: 16),
                  Text(notice),
                ],
                const SizedBox(height: 24),
                if (_signOutError case final error?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        key: const Key('account-sign-out-error'),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  key: const Key('sign-out'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: _signingOut ? null : _signOut,
                  icon: const Icon(Icons.logout),
                  label: Text(_signingOut ? 'Signing out…' : 'Sign out'),
                ),
                if (widget.accountAction case final action?
                    when !_signingOut) ...[
                  const SizedBox(height: 8),
                  action,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
