import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../widgets/common.dart';
import 'record_entry_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.services});
  final WorkoutUiServices services;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Session>> _history;

  @override
  void initState() {
    super.initState();
    _history = widget.services.guard(widget.services.logging.history);
    widget.services.logging.addListener(_reload);
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services == widget.services) return;
    oldWidget.services.logging.removeListener(_reload);
    widget.services.logging.addListener(_reload);
    _history = widget.services.guard(widget.services.logging.history);
  }

  @override
  void dispose() {
    widget.services.logging.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted || !widget.services.isActive) return;
    setState(() {
      _history = widget.services.guard(widget.services.logging.history);
    });
  }

  Future<void> _refresh() async {
    await requestSync(widget.services);
    if (mounted && widget.services.isActive) _reload();
  }

  Future<void> _open(Session session) async {
    if (!widget.services.isActive) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutDetailScreen(
          services: widget.services,
          sessionId: session.id,
        ),
      ),
    );
    if (mounted && widget.services.isActive) _reload();
  }

  @override
  Widget build(BuildContext context) => FutureContent<List<Session>>(
    services: widget.services,
    future: _history,
    onRetry: _reload,
    builder: (sessions) => ContentWidth(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            AnimatedBuilder(
              animation: widget.services.sync,
              builder: (context, _) {
                if (widget.services.sync.status.state == SyncState.upToDate) {
                  return const SizedBox.shrink();
                }
                return const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Notice(
                    'Recent workouts from your other devices may be missing. '
                    'Sync from Account to try again.',
                  ),
                );
              },
            ),
            if (sessions.isEmpty)
              const Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('No workout history yet'),
                    SizedBox(height: 8),
                    Text('Workouts you record will appear here, newest first.'),
                  ],
                ),
              )
            else
              Panel(
                padding: 0,
                child: Column(
                  children: [
                    for (final session in sessions)
                      ListTile(
                        key: ValueKey('session-${session.id}'),
                        onTap: () => _open(session),
                        title: Text(dateLabel(session.sessionDate)),
                        subtitle: Text(
                          '${session.entries.length} exercise '
                          '${session.entries.length == 1 ? 'entry' : 'entries'}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({
    super.key,
    required this.services,
    required this.sessionId,
  });
  final WorkoutUiServices services;
  final String sessionId;

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  late Future<Session?> _session;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _session = _load();
    widget.services.logging.addListener(_reload);
  }

  @override
  void didUpdateWidget(covariant WorkoutDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services == widget.services &&
        oldWidget.sessionId == widget.sessionId) {
      return;
    }
    oldWidget.services.logging.removeListener(_reload);
    widget.services.logging.addListener(_reload);
    _session = _load();
  }

  @override
  void dispose() {
    widget.services.logging.removeListener(_reload);
    super.dispose();
  }

  Future<Session?> _load() => widget.services.guard(
    () => widget.services.logging.workout(widget.sessionId),
  );
  void _reload() {
    if (!mounted || !widget.services.isActive) return;
    setState(() {
      _session = _load();
    });
  }

  Future<void> _edit(ExerciseEntry entry) async {
    if (!widget.services.isActive) return;
    final exercise = widget.services.catalog.byId(entry.exerciseId);
    if (exercise == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => RecordEntryScreen(
          services: widget.services,
          exercise: exercise,
          entry: entry,
        ),
      ),
    );
    if (mounted && widget.services.isActive) _reload();
  }

  Future<void> _delete(ExerciseEntry entry) async {
    if (_deleting || !_canUpdate) return;
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text(
          '${widget.services.catalog.nameOf(entry.exerciseId)}\n'
          '${entryLabel(entry)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_canUpdate) return;
    setState(() => _deleting = true);
    try {
      await widget.services.guard(
        () => widget.services.logging.deleteEntry(entry),
      );
      if (!_canUpdate) return;
      unawaited(requestSync(widget.services));
      _reload();
    } on Exception catch (error) {
      if (mounted && widget.services.isActive) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(failureMessage(error, 'The entry was not deleted.')),
          ),
        );
      }
    } finally {
      if (_canUpdate) setState(() => _deleting = false);
    }
  }

  bool get _canUpdate => mounted && widget.services.isActive;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Workout detail')),
    body: FutureContent<Session?>(
      services: widget.services,
      future: _session,
      onRetry: _reload,
      builder: (session) => ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (session == null || session.entries.isEmpty)
              const Panel(child: Text('This workout has no saved entries.'))
            else ...[
              Text(
                dateLabel(session.sessionDate),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Panel(
                padding: 0,
                child: Column(
                  children: [
                    for (final entry in session.entries)
                      EntryTile(
                        entry: entry,
                        services: widget.services,
                        onTap: _deleting ? null : () => _edit(entry),
                        trailing: IconButton(
                          tooltip:
                              'Delete ${widget.services.catalog.nameOf(entry.exerciseId)}',
                          onPressed: _deleting ? null : () => _delete(entry),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text('Select an entry to edit its weight, sets or reps.'),
            ],
          ],
        ),
      ),
    ),
  );
}
