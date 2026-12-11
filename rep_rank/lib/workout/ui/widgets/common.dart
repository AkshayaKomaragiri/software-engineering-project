import 'package:material_ui/material_ui.dart';

import '../../../components/auth/auth_gateway.dart';
import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../../../theme/rep_rank_theme.dart';

String numberLabel(num value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(1);
}

String dateLabel(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

String workoutWeightLabel(double weight) => weight == weight.truncateToDouble()
    ? weight.toInt().toString()
    : weight.toString();

String entryLabel(ExerciseEntry entry) => setsLabel(entry.setDetails);

String setsLabel(List<WorkoutSet> sets) {
  if (sets.isEmpty) return 'No sets';
  if (sets.every((set) => set == sets.first)) {
    final set = sets.first;
    return '${sets.length} × ${set.reps} @ ${workoutWeightLabel(set.weight)} lb';
  }
  return sets
      .map((set) => '${set.reps} @ ${workoutWeightLabel(set.weight)} lb')
      .join(' · ');
}

String failureMessage(Object? error, String fallback) {
  if (error is ServiceFailure) return error.message;
  if (error is AuthFailure) return error.problem.message;
  return fallback;
}

class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: child,
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 16});
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Material(
    color: RepRankPalette.of(context).surface,
    shape: RoundedRectangleBorder(
      side: BorderSide(color: RepRankPalette.of(context).border),
      borderRadius: BorderRadius.circular(10),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: EdgeInsets.all(padding),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice(this.message, {super.key, this.isError = false});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = RepRankPalette.of(context);
    final color = isError ? colors.error : colors.warning;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(message, style: TextStyle(color: color)),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        letterSpacing: 0.8,
        color: RepRankPalette.of(context).muted,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class FutureContent<T> extends StatelessWidget {
  const FutureContent({
    super.key,
    required this.future,
    required this.services,
    required this.builder,
    required this.onRetry,
  });
  final Future<T> future;
  final WorkoutUiServices services;
  final Widget Function(T value) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (!services.isActive) return const SizedBox.shrink();
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Notice(
                  failureMessage(
                    snapshot.error,
                    'Could not load your records.',
                  ),
                  isError: true,
                ),
                TextButton(onPressed: onRetry, child: const Text('Try again')),
              ],
            ),
          ),
        );
      }
      return builder(snapshot.data as T);
    },
  );
}

class EntryTile extends StatelessWidget {
  const EntryTile({
    super.key,
    required this.entry,
    required this.services,
    this.onTap,
    this.trailing,
  });
  final ExerciseEntry entry;
  final WorkoutUiServices services;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: services.isActive ? onTap : null,
    title: Text(
      services.catalog.nameOf(entry.exerciseId),
      style: const TextStyle(fontWeight: FontWeight.w600),
    ),
    subtitle: Text(entryLabel(entry)),
    trailing: trailing ?? const Icon(Icons.chevron_right),
  );
}

Future<void> requestSync(WorkoutUiServices services) async {
  if (!services.isActive) return;
  try {
    await services.guard(services.sync.syncNow);
  } on Exception {
    // SyncService exposes the failure through status. The local save stands.
  }
}

Future<bool> chooseGoal(
  BuildContext context,
  WorkoutUiServices services,
) async {
  if (!services.isActive || !context.mounted) return false;
  final value = await showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.8,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Weekly workout goal',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('A week runs Monday to Sunday.'),
          ),
          for (var value = 1; value <= 7; value++)
            ListTile(
              title: Text(
                '$value ${value == 1 ? 'session' : 'sessions'} a week',
              ),
              onTap: () => Navigator.pop(context, value),
            ),
          ListTile(
            title: const Text('No weekly goal'),
            onTap: () => Navigator.pop(context, 0),
          ),
        ],
      ),
    ),
  );
  if (value == null || !context.mounted || !services.isActive) return false;
  try {
    await services.guard(
      () => services.goals.setGoal(value == 0 ? null : value),
    );
    return services.isActive;
  } on Exception catch (error) {
    if (context.mounted && services.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(failureMessage(error, 'Your goal was not saved.')),
        ),
      );
    }
    return false;
  }
}
