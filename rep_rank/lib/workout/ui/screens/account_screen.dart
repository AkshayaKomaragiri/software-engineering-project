import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../../../theme/appearance.dart';
import '../widgets/common.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.services, this.accountAction});
  final WorkoutUiServices services;
  final Widget? accountAction;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late Future<int?> _goal;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _goal = widget.services.guard(widget.services.goals.goal);
    widget.services.goals.addListener(_reloadGoal);
  }

  @override
  void didUpdateWidget(covariant AccountScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services == widget.services) return;
    oldWidget.services.goals.removeListener(_reloadGoal);
    widget.services.goals.addListener(_reloadGoal);
    _goal = widget.services.guard(widget.services.goals.goal);
  }

  @override
  void dispose() {
    widget.services.goals.removeListener(_reloadGoal);
    super.dispose();
  }

  void _reloadGoal() {
    if (!mounted || !widget.services.isActive) return;
    setState(() {
      _goal = widget.services.guard(widget.services.goals.goal);
    });
  }

  Future<void> _editGoal() async {
    if (await chooseGoal(context, widget.services) && mounted) {
      _reloadGoal();
    }
  }

  Future<void> _signOut() async {
    if (_busy || !widget.services.isActive) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.services.auth.signOut();
    } on Exception catch (error) {
      if (mounted && widget.services.isActive) {
        setState(
          () =>
              _error = failureMessage(error, 'Could not sign out. Try again.'),
        );
      }
    } finally {
      if (mounted && widget.services.isActive) setState(() => _busy = false);
    }
  }

  Future<void> _sync() async {
    if (_busy || !widget.services.isActive) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.services.guard(widget.services.sync.syncNow);
    } on Exception catch (error) {
      if (mounted && widget.services.isActive) {
        setState(
          () => _error = failureMessage(
            error,
            'Sync failed. Your local entries are kept.',
          ),
        );
      }
    } finally {
      if (mounted && widget.services.isActive) setState(() => _busy = false);
    }
  }

  Widget _appearanceSettings() {
    final appearance = AppearanceScope.maybeOf(context);
    if (appearance == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Appearance'),
        Panel(
          child: RadioGroup<ThemeMode>(
            groupValue: appearance.mode,
            onChanged: (mode) {
              if (mode != null) unawaited(appearance.setMode(mode));
            },
            child: Column(
              children: [
                RadioListTile<ThemeMode>(
                  key: const Key('appearance-system'),
                  value: ThemeMode.system,
                  enabled: !appearance.saving,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('System'),
                  subtitle: const Text('Use device appearance'),
                ),
                RadioListTile<ThemeMode>(
                  key: const Key('appearance-light'),
                  value: ThemeMode.light,
                  enabled: !appearance.saving,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Light'),
                ),
                RadioListTile<ThemeMode>(
                  key: const Key('appearance-dark'),
                  value: ThemeMode.dark,
                  enabled: !appearance.saving,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dark'),
                ),
              ],
            ),
          ),
        ),
        if (appearance.error case final error?) ...[
          const SizedBox(height: 12),
          Notice(error, isError: true),
        ],
      ],
    );
  }

  String _statusLabel(SyncState state) => switch (state) {
    SyncState.localOnly => 'Local only',
    SyncState.neverSynced => 'Not synced yet',
    SyncState.syncing => 'Syncing…',
    SyncState.upToDate => 'Up to date',
    SyncState.failed => 'Sync failed',
  };

  @override
  Widget build(BuildContext context) => !widget.services.isActive
      ? const SizedBox.shrink()
      : ContentWidth(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.account_circle_outlined, size: 40),
                    const SizedBox(height: 12),
                    Text(widget.services.scope.account.email ?? 'Signed in'),
                  ],
                ),
              ),
              const SectionLabel('Cloud synchronization'),
              AnimatedBuilder(
                animation: widget.services.sync,
                builder: (context, _) {
                  if (!widget.services.isActive) return const SizedBox.shrink();
                  final status = widget.services.sync.status;
                  return Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _statusLabel(status.state),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text('${status.pending} changes pending'),
                        if (status.lastSyncedAt != null)
                          Text(
                            'Last synced ${dateLabel(status.lastSyncedAt!.toLocal())}',
                          ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          key: const Key('sync-now'),
                          onPressed: _busy || status.state == SyncState.syncing
                              ? null
                              : _sync,
                          icon: const Icon(Icons.sync),
                          label: const Text('Sync now'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SectionLabel('Weekly workout goal'),
              FutureBuilder<int?>(
                future: _goal,
                builder: (context, snapshot) {
                  if (!widget.services.isActive) return const SizedBox.shrink();
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Panel(
                      child: Text('Loading your weekly goal…'),
                    );
                  }
                  if (snapshot.hasError) {
                    return Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Notice(
                            'Your weekly goal could not be loaded.',
                            isError: true,
                          ),
                          TextButton(
                            key: const Key('retry-account-goal'),
                            onPressed: _busy ? null : _reloadGoal,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    );
                  }
                  return Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          snapshot.data == null
                              ? 'No weekly goal set'
                              : '${snapshot.data} sessions per week',
                        ),
                        TextButton(
                          key: const Key('account-goal'),
                          onPressed: _busy ? null : _editGoal,
                          child: const Text('Change goal'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              _appearanceSettings(),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Notice(_error!, isError: true),
              ],
              const SizedBox(height: 24),
              OutlinedButton.icon(
                key: const Key('sign-out'),
                onPressed: _busy ? null : _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
              if (widget.accountAction case final action? when !_busy) ...[
                const SizedBox(height: 8),
                action,
              ],
            ],
          ),
        );
}
