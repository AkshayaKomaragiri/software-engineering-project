import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../widgets/common.dart';
import 'choose_exercise_screen.dart';
import 'record_entry_screen.dart';

class RecordSessionScreen extends StatefulWidget {
  const RecordSessionScreen({super.key, required this.services});

  final WorkoutUiServices services;

  @override
  State<RecordSessionScreen> createState() => _RecordSessionScreenState();
}

class _RecordSessionScreenState extends State<RecordSessionScreen> {
  final List<SessionExercise> _exercises = [];
  bool _saving = false;
  bool _confirmingDiscard = false;
  String? _error;

  bool get _active => mounted && widget.services.isActive;

  Future<void> _addExercise() async {
    final exercise = await Navigator.push<Exercise>(
      context,
      MaterialPageRoute(
        builder: (_) => ChooseExerciseScreen(services: widget.services),
      ),
    );
    if (!_active || exercise == null) return;
    await _editSets(exercise);
  }

  Future<void> _editSets(Exercise exercise, {int? index}) async {
    final sets = await Navigator.push<List<WorkoutSet>>(
      context,
      MaterialPageRoute(
        builder: (_) => RecordEntryScreen.draft(
          services: widget.services,
          exercise: exercise,
          draftSets: index == null ? const [] : _exercises[index].sets,
        ),
      ),
    );
    if (!_active || sets == null) return;
    setState(() {
      final updated = (exercise: exercise, sets: sets);
      if (index == null) {
        _exercises.add(updated);
      } else {
        _exercises[index] = updated;
      }
    });
  }

  Future<void> _finish() async {
    if (!_active || _saving || _exercises.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final session = await widget.services.guard(
        () => widget.services.logging.recordSession(List.of(_exercises)),
      );
      if (!mounted || !widget.services.isActive) return;
      unawaited(requestSync(widget.services));
      Navigator.pop(context, session);
    } on Exception catch (error) {
      if (!_active) return;
      setState(() {
        _saving = false;
        _error = failureMessage(
          error,
          'Could not save the session. Try again.',
        );
      });
    }
  }

  Future<void> _discard() async {
    if (!_active || _saving || _confirmingDiscard) return;
    _confirmingDiscard = true;
    final discard = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Discard this session?'),
        content: const Text('The exercises in this draft will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep recording'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    _confirmingDiscard = false;
    if (mounted && widget.services.isActive && discard == true) {
      Navigator.pop(context);
    }
  }

  Widget _exerciseTile(int index, SessionExercise item) => ListTile(
    title: Text(item.exercise.name),
    subtitle: Text(setsLabel(item.sets)),
    onTap: _saving ? null : () => _editSets(item.exercise, index: index),
    trailing: IconButton(
      tooltip: 'Remove ${item.exercise.name}',
      icon: const Icon(Icons.close),
      onPressed: _saving
          ? null
          : () => setState(() => _exercises.removeAt(index)),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope<Session>(
    canPop: !_saving && _exercises.isEmpty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_discard());
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('Record session')),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final (index, item) in _exercises.indexed)
              _exerciseTile(index, item),
            OutlinedButton.icon(
              onPressed: _saving ? null : _addExercise,
              icon: const Icon(Icons.add),
              label: const Text('Add exercise'),
            ),
            if (_error case final error?) Notice(error, isError: true),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || _exercises.isEmpty ? null : _finish,
              child: Text(_saving ? 'Saving...' : 'Save session'),
            ),
          ],
        ),
      ),
    ),
  );
}
