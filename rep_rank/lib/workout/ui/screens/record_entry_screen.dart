import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/logging/entry_validation.dart';
import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../../../theme/rep_rank_theme.dart';
import '../widgets/common.dart';

class RecordEntryScreen extends StatefulWidget {
  const RecordEntryScreen({
    super.key,
    required this.services,
    required this.exercise,
    required ExerciseEntry this.entry,
  }) : draftSets = null;

  const RecordEntryScreen.draft({
    super.key,
    required this.services,
    required this.exercise,
    this.draftSets = const [],
  }) : entry = null;
  final WorkoutUiServices services;
  final Exercise exercise;
  final ExerciseEntry? entry;
  final List<WorkoutSet>? draftSets;

  @override
  State<RecordEntryScreen> createState() => _RecordEntryScreenState();
}

typedef _SetFields = ({
  TextEditingController weight,
  TextEditingController reps,
});

class _RecordEntryScreenState extends State<RecordEntryScreen> {
  final List<_SetFields> _sets = [];
  late Future<PreviousPerformance?> _previous;
  Map<String, String> _errors = {};
  String? _saveError;
  ExerciseEntry? _saved;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final set in widget.draftSets ?? widget.entry!.setDetails) {
      _sets.add(
        _newSet(weight: workoutWeightLabel(set.weight), reps: '${set.reps}'),
      );
    }
    if (_sets.isEmpty) _sets.add(_newSet());
    _previous = widget.services.guard(
      () => widget.services.logging.previousPerformance(widget.exercise.id),
    );
  }

  bool get _canUpdate => mounted && widget.services.isActive;

  _SetFields _newSet({String weight = '', String reps = '8'}) => (
    weight: TextEditingController(text: weight)..addListener(_refreshEstimate),
    reps: TextEditingController(text: reps)..addListener(_refreshEstimate),
  );

  void _refreshEstimate() {
    if (_canUpdate) setState(() {});
  }

  void _disposeSet(_SetFields set) {
    set.weight.dispose();
    set.reps.dispose();
  }

  @override
  void dispose() {
    for (final set in _sets) {
      _disposeSet(set);
    }
    super.dispose();
  }

  void _addSet() {
    final previous = _sets.last;
    setState(
      () => _sets.add(
        _newSet(weight: previous.weight.text, reps: previous.reps.text),
      ),
    );
  }

  void _removeSet(int index) {
    FocusScope.of(context).unfocus();
    final removed = _sets[index];
    setState(() {
      _sets.removeAt(index);
      _errors = {};
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _disposeSet(removed));
  }

  Future<void> _save() async {
    if (_busy || !_canUpdate) return;
    FocusScope.of(context).unfocus();
    final input = EntryInput.perSet([
      for (final set in _sets) (weight: set.weight.text, reps: set.reps.text),
    ]);
    final entry = widget.entry;
    if (entry == null) {
      _saveDraft(input);
      return;
    }
    setState(() {
      _busy = true;
      _errors = {};
      _saveError = null;
    });
    try {
      final result = await widget.services.guard(
        () => widget.services.logging.updateEntry(entry, input),
      );
      if (!_canUpdate) return;
      setState(() {
        switch (result) {
          case SavedEntry(:final entry):
            _saved = entry;
          case InvalidEntry(:final errors):
            _errors = errors;
          case StorageFailed(:final message):
            _saveError = message;
        }
      });
      if (result is SavedEntry) unawaited(requestSync(widget.services));
    } on Exception catch (error) {
      if (_canUpdate) {
        setState(() {
          _saveError = failureMessage(
            error,
            'The entry was not saved. Your values are kept — try saving again.',
          );
        });
      }
    } finally {
      if (_canUpdate) setState(() => _busy = false);
    }
  }

  void _saveDraft(EntryInput input) {
    final check = checkSets(input);
    final sets = check.values;
    if (sets == null) {
      setState(() => _errors = check.errors);
      return;
    }
    Navigator.pop(context, sets);
  }

  double? get _estimate {
    double? best;
    for (final set in _sets) {
      final weight = parseWeight(set.weight.text);
      final reps = parseWholeNumber(set.reps.text, max: maxReps);
      if (weight == null || reps == null) continue;
      final estimate = estimateOneRepMax(weight, reps);
      if (best == null || estimate > best) best = estimate;
    }
    return best;
  }

  Widget _setRow(int index, _SetFields set) => Panel(
    key: ObjectKey(set.weight),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: Text('Set ${index + 1}')),
            if (_sets.length > 1)
              IconButton(
                tooltip: 'Remove set ${index + 1}',
                onPressed: _busy ? null : () => _removeSet(index),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        _field(
          name: 'weight-$index',
          label: 'Weight (lb)',
          controller: set.weight,
          maximum: maxWeight.toInt(),
          decimal: true,
        ),
        _field(
          name: 'reps-$index',
          label: 'Reps',
          controller: set.reps,
          maximum: maxReps,
        ),
      ],
    ),
  );

  Widget _field({
    required String name,
    required String label,
    required TextEditingController controller,
    required int maximum,
    bool decimal = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: ValueKey(name),
            controller: controller,
            enabled: !_busy,
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: label,
              errorText: _errors[name],
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Decrease $label',
          onPressed: _busy
              ? null
              : () => _step(controller, -1, maximum, decimal: decimal),
          icon: const Icon(Icons.remove_circle_outline),
        ),
        IconButton(
          tooltip: 'Increase $label',
          onPressed: _busy
              ? null
              : () => _step(controller, 1, maximum, decimal: decimal),
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    ),
  );

  void _step(
    TextEditingController controller,
    int delta,
    int maximum, {
    bool decimal = false,
  }) {
    final current = double.tryParse(controller.text) ?? 0;
    final finite = current.isFinite ? current : 0.0;
    if (decimal) {
      final next = (finite + delta).clamp(0, maximum).toDouble();
      if (next <= 0) return;
      controller.text = next.toString();
      return;
    }
    controller.text = (finite.toInt() + delta).clamp(1, maximum).toString();
  }

  Widget _lastTime() => FutureBuilder<PreviousPerformance?>(
    future: _previous,
    builder: (context, snapshot) {
      if (!widget.services.isActive) return const SizedBox.shrink();
      String text;
      if (snapshot.connectionState != ConnectionState.done) {
        text = 'Loading previous performance…';
      } else if (snapshot.hasError) {
        text =
            'Previous performance could not be loaded. You can still record.';
      } else if (snapshot.data == null) {
        text =
            'No previous record for this exercise. '
            'Enter today\'s values to start your history.';
      } else {
        text =
            '${dateLabel(snapshot.data!.date)}\n'
            '${entryLabel(snapshot.data!.entry)}';
      }
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'LAST TIME',
              style: TextStyle(color: RepRankPalette.of(context).muted),
            ),
            const SizedBox(height: 8),
            Text(text),
          ],
        ),
      );
    },
  );

  Widget _confirmation() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Icon(
        Icons.check_circle_outline,
        size: 48,
        color: RepRankPalette.of(context).success,
      ),
      const SizedBox(height: 16),
      Text(
        'Entry saved',
        key: const Key('save-confirmation'),
        style: Theme.of(context).textTheme.headlineSmall,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 12),
      Panel(child: Text('${widget.exercise.name}\n${entryLabel(_saved!)}')),
      const SizedBox(height: 12),
      const Text(
        'Saved on this device. Cloud availability is shown in Account.',
      ),
      const SizedBox(height: 24),
      FilledButton(
        key: const Key('entry-done'),
        onPressed: () {
          if (widget.services.isActive) Navigator.pop(context);
        },
        child: const Text('Done'),
      ),
    ],
  );

  String get _saveLabel {
    if (_busy) return 'Saving...';
    return widget.entry == null ? 'Save exercise' : 'Save entry';
  }

  List<Widget> _form(BuildContext context) => [
    Text(
      widget.exercise.name,
      style: Theme.of(context).textTheme.headlineSmall,
    ),
    Text('${widget.exercise.category} · ${widget.exercise.equipment}'),
    const SizedBox(height: 20),
    _lastTime(),
    const SectionLabel('Today’s performance'),
    for (final (index, set) in _sets.indexed) ...[
      _setRow(index, set),
      const SizedBox(height: 8),
    ],
    OutlinedButton.icon(
      onPressed: _busy || _sets.length >= maxSets ? null : _addSet,
      icon: const Icon(Icons.add),
      label: const Text('Add set'),
    ),
    const SizedBox(height: 12),
    Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Best estimated 1RM: ${_estimate == null ? '—' : '${numberLabel(_estimate!)} lb'}',
          ),
          const SizedBox(height: 8),
          const Text(
            'An estimate from your logged lifts, not a fitness assessment.',
          ),
        ],
      ),
    ),
    if (_saveError != null) ...[
      const SizedBox(height: 16),
      Notice(_saveError!, isError: true),
    ],
    const SizedBox(height: 24),
    FilledButton(
      key: const Key('entry-save'),
      onPressed: _busy ? null : _save,
      child: Text(_saveLabel),
    ),
  ];

  @override
  Widget build(BuildContext context) => !widget.services.isActive
      ? const SizedBox.shrink()
      : Scaffold(
          appBar: AppBar(
            title: Text(
              widget.entry == null ? 'Record exercise' : 'Edit entry',
            ),
          ),
          body: ContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: _saved != null ? [_confirmation()] : _form(context),
            ),
          ),
        );
}
