import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../components/sync/sync_record.dart' show dateOnly;
import '../../domain/models.dart';
import '../../../theme/rep_rank_theme.dart';
import '../widgets/common.dart';
import 'record_entry_screen.dart';
import 'record_session_screen.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.services});
  final WorkoutUiServices services;
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late Future<(List<Session>, GoalProgress)> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
    widget.services.logging.addListener(_reload);
    widget.services.goals.addListener(_reload);
  }

  @override
  void didUpdateWidget(covariant TodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services == widget.services) return;
    oldWidget.services.logging.removeListener(_reload);
    oldWidget.services.goals.removeListener(_reload);
    widget.services.logging.addListener(_reload);
    widget.services.goals.addListener(_reload);
    _data = _load();
  }

  @override
  void dispose() {
    widget.services.logging.removeListener(_reload);
    widget.services.goals.removeListener(_reload);
    super.dispose();
  }

  Future<(List<Session>, GoalProgress)> _load() => widget.services.guard(
    () => (_todaysSessions(), widget.services.goals.progress()).wait,
  );

  Future<List<Session>> _todaysSessions() async {
    final today = dateOnly(widget.services.now());
    final history = await widget.services.logging.history();
    return history
        .where((session) => dateOnly(session.sessionDate) == today)
        .toList();
  }

  void _reload() {
    if (!mounted || !widget.services.isActive) return;
    setState(() {
      _data = _load();
    });
  }

  Future<void> _record() async {
    if (!widget.services.isActive) return;
    final session = await Navigator.push<Session>(
      context,
      MaterialPageRoute(
        builder: (_) => RecordSessionScreen(services: widget.services),
      ),
    );
    if (!mounted || !widget.services.isActive || session == null) return;
    _reload();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Session saved')));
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

  Future<void> _goal() async {
    if (await chooseGoal(context, widget.services) && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) =>
      FutureContent<(List<Session>, GoalProgress)>(
        services: widget.services,
        future: _data,
        onRetry: _reload,
        builder: (data) {
          final (sessions, progress) = data;
          return ContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  dateLabel(widget.services.now()),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SectionLabel('This week'),
                _WeeklyGoalCard(progress: progress, onEdit: _goal),
                const SectionLabel('Today'),
                if (sessions.isEmpty)
                  const Panel(child: Text('No sessions recorded yet')),
                for (final session in sessions) ...[
                  Panel(
                    padding: 0,
                    child: Column(
                      children: [
                        for (final entry in session.entries)
                          EntryTile(
                            entry: entry,
                            services: widget.services,
                            onTap: () => _edit(entry),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('record-session'),
                  onPressed: _record,
                  icon: const Icon(Icons.add),
                  label: const Text('Record session'),
                ),
              ],
            ),
          );
        },
      );
}

class _WeeklyGoalCard extends StatelessWidget {
  const _WeeklyGoalCard({required this.progress, required this.onEdit});

  final GoalProgress progress;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = progress.goal;
    final completed = progress.completed;
    final sessions = (goal ?? completed) == 1 ? 'session' : 'sessions';
    final count = goal == null ? '$completed' : '$completed of $goal';
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$count $sessions completed',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (goal != null) ...[
            const SizedBox(height: 14),
            ExcludeSemantics(
              child: Row(
                spacing: 6,
                children: [
                  for (var session = 0; session < goal; session++)
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: session < completed
                              ? RepRankPalette.of(context).accent
                              : RepRankPalette.of(context).border,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const SizedBox(height: 10),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            progress.reached ? 'Weekly goal reached' : 'Monday to Sunday',
            style: theme.textTheme.bodyMedium,
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: onEdit,
              child: const Text('Set weekly goal'),
            ),
          ),
        ],
      ),
    );
  }
}
