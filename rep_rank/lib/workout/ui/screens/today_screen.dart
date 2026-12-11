import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../../../theme/rep_rank_theme.dart';
import '../widgets/common.dart';
import 'choose_exercise_screen.dart';
import 'record_entry_screen.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.services});
  final WorkoutUiServices services;
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late Future<(Session?, GoalProgress)> _data;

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

  Future<(Session?, GoalProgress)> _load() => widget.services.guard(
    () => (
      widget.services.logging.todaysWorkout(),
      widget.services.goals.progress(),
    ).wait,
  );

  void _reload() {
    if (!mounted || !widget.services.isActive) return;
    setState(() {
      _data = _load();
    });
  }

  Future<void> _record() async {
    if (!widget.services.isActive) return;
    final exercise = await Navigator.push<Exercise>(
      context,
      MaterialPageRoute(
        builder: (_) => ChooseExerciseScreen(services: widget.services),
      ),
    );
    if (exercise == null || !mounted || !widget.services.isActive) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RecordEntryScreen(services: widget.services, exercise: exercise),
      ),
    );
    if (mounted && widget.services.isActive) _reload();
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
  Widget build(BuildContext context) => FutureContent<(Session?, GoalProgress)>(
    services: widget.services,
    future: _data,
    onRetry: _reload,
    builder: (data) {
      final (session, progress) = data;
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
            const SectionLabel('Today’s workout'),
            if (session == null || session.entries.isEmpty)
              const Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('No exercises recorded yet'),
                    SizedBox(height: 8),
                    Text(
                      'Tap Record exercise, find the exercise by name, then enter the weight, sets and reps.',
                    ),
                  ],
                ),
              )
            else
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
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('record-exercise'),
              onPressed: _record,
              icon: const Icon(Icons.add),
              label: const Text('Record exercise'),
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
