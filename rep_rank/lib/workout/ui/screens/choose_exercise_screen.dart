import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../../../theme/rep_rank_theme.dart';

class ChooseExerciseScreen extends StatefulWidget {
  const ChooseExerciseScreen({super.key, required this.services});

  final WorkoutUiServices services;

  @override
  State<ChooseExerciseScreen> createState() => _ChooseExerciseScreenState();
}

class _ChooseExerciseScreenState extends State<ChooseExerciseScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.services.isActive) return const SizedBox.shrink();
    final exercises = widget.services.logging.findExercises(_search.text);
    return Scaffold(
      appBar: AppBar(title: const Text('Choose an exercise')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: TextField(
                      key: const Key('exercise-search'),
                      controller: _search,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Exercise name, e.g. bench or squat',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _search.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ),
                ),
                if (exercises.isEmpty)
                  SliverToBoxAdapter(child: _emptyState(context))
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    sliver: SliverList.builder(
                      itemCount: exercises.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _exerciseTile(exercises[index]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _exerciseTile(Exercise exercise) {
    final palette = RepRankPalette.of(context);
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey('exercise-${exercise.id}'),
        minVerticalPadding: 8,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: _ExerciseThumbnail(exercise.id),
        title: Text(
          exercise.name,
          style: TextStyle(color: palette.ink, fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${exercise.category} · ${exercise.equipment}'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () {
          if (widget.services.isActive) {
            Navigator.pop<Exercise>(context, exercise);
          }
        },
      ),
    );
  }

  Widget _emptyState(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
    child: Column(
      children: [
        Icon(
          Icons.search_off_rounded,
          size: 36,
          color: RepRankPalette.of(context).ink,
        ),
        const SizedBox(height: 16),
        Text(
          'No exercises found',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text(
          'Try another exercise name or a shorter search.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () {
            _search.clear();
            setState(() {});
          },
          child: const Text('Show all exercises'),
        ),
      ],
    ),
  );
}

class _ExerciseThumbnail extends StatelessWidget {
  const _ExerciseThumbnail(this.exerciseId);

  final String exerciseId;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 68,
      height: 52,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: RepRankColors.paper,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Image.asset(
              'assets/exercises/$exerciseId.webp',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => const Icon(
                Icons.fitness_center_rounded,
                size: 22,
                color: RepRankColors.muted,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
