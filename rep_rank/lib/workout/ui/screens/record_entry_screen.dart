import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../domain/models.dart';
import '../../../theme/rep_rank_theme.dart';
import '../widgets/common.dart';
import 'choose_exercise_screen.dart';

class RecordEntryScreen extends StatefulWidget {
  const RecordEntryScreen({
    super.key,
    required this.services,
    required this.exercise,
    this.entry,
  });
  final WorkoutUiServices services;
  final Exercise exercise;
  final ExerciseEntry? entry;

  @override
  State<RecordEntryScreen> createState() => _RecordEntryScreenState();
}

class _RecordEntryScreenState extends State<RecordEntryScreen> {
  late Exercise _exercise;
  late final TextEditingController _weight;
  late final TextEditingController _sets;
  late final TextEditingController _reps;
  late Future<PreviousPerformance?> _previous;
  Future<List<Session>?>? _feedbackHistory;
  Map<String, String> _errors = {};
  String? _saveError;
  ExerciseEntry? _saved;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _exercise = widget.exercise;
    _weight = TextEditingController(
      text: widget.entry == null ? '' : widget.entry!.weight.toString(),
    );
    _sets = TextEditingController(text: '${widget.entry?.sets ?? 3}');
    _reps = TextEditingController(text: '${widget.entry?.reps ?? 8}');
    _previous = widget.services.guard(
      () => widget.services.logging.previousPerformance(_exercise.id),
    );
    for (final controller in [_weight, _sets, _reps]) {
      controller.addListener(_refreshEstimate);
    }
  }

  bool get _canUpdate => mounted && widget.services.isActive;

  void _refreshEstimate() {
    if (_canUpdate) setState(() {});
  }

  @override
  void dispose() {
    for (final controller in [_weight, _sets, _reps]) {
      controller.removeListener(_refreshEstimate);
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_canUpdate) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = {};
      _saveError = null;
    });
    try {
      final input = EntryInput(
        weight: _weight.text.trim(),
        sets: _sets.text.trim(),
        reps: _reps.text.trim(),
      );
      final service = widget.services.logging;
      final result = await widget.services.guard(
        () => widget.entry == null
            ? service.recordEntry(_exercise.id, input)
            : service.updateEntry(widget.entry!, input),
      );
      if (!_canUpdate) return;
      setState(() {
        switch (result) {
          case SavedEntry(:final entry):
            _saved = entry;
            if (widget.entry == null) {
              _feedbackHistory = _loadFeedbackHistory();
            }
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

  Future<void> _recordAnother() async {
    if (!widget.services.isActive) return;
    final exercise = await Navigator.push<Exercise>(
      context,
      MaterialPageRoute(
        builder: (_) => ChooseExerciseScreen(services: widget.services),
      ),
    );
    if (exercise == null || !mounted || !widget.services.isActive) return;
    setState(() {
      _exercise = exercise;
      _saved = null;
      _errors = {};
      _saveError = null;
      _weight.clear();
      _sets.text = '3';
      _reps.text = '8';
      _previous = widget.services.guard(
        () => widget.services.logging.previousPerformance(exercise.id),
      );
      _feedbackHistory = null;
    });
  }

  Future<List<Session>?> _loadFeedbackHistory() async {
    try {
      return await widget.services.guard(widget.services.logging.history);
    } catch (_) {
      return null;
    }
  }

  String? _feedback(List<Session> history) {
    final saved = _saved!;
    final previous = _previousPerformances(history, saved);
    if (previous.isEmpty) return 'First ${_exercise.name} logged';
    final comparable =
        previous
            .where((performance) => performance.entry.reps == saved.reps)
            .toList()
          ..sort(_latestPerformanceFirst);
    if (comparable.isEmpty) return null;
    final difference = saved.weight - comparable.first.entry.weight;
    if (difference == 0) {
      return 'Same weight as last time at ${saved.reps} reps';
    }
    final amount = double.parse(difference.abs().toStringAsPrecision(12));
    final label = amount == amount.truncateToDouble()
        ? amount.toInt().toString()
        : amount.toString();
    final direction = difference > 0 ? 'heavier' : 'lighter';
    return '$label lb $direction than last time at ${saved.reps} reps';
  }

  List<PreviousPerformance> _previousPerformances(
    List<Session> history,
    ExerciseEntry saved,
  ) => [
    for (final session in history)
      for (final entry in session.entries)
        if (!entry.deleted &&
            entry.id != saved.id &&
            entry.userId == saved.userId &&
            entry.exerciseId == saved.exerciseId)
          PreviousPerformance(date: session.sessionDate, entry: entry),
  ];

  int _latestPerformanceFirst(
    PreviousPerformance left,
    PreviousPerformance right,
  ) {
    final dateOrder = right.date.compareTo(left.date);
    if (dateOrder != 0) return dateOrder;
    return right.entry.updatedAt.compareTo(left.entry.updatedAt);
  }

  Widget _friendlyFeedback() {
    if (widget.entry != null || !widget.services.isActive) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<List<Session>?>(
      future: _feedbackHistory,
      builder: (context, snapshot) {
        if (!widget.services.isActive) return const SizedBox.shrink();
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final history = snapshot.data;
        if (history == null) return const SizedBox.shrink();
        final feedback = _feedback(history);
        if (feedback == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Semantics(
            liveRegion: true,
            child: Text(
              feedback,
              key: const Key('save-feedback'),
              textAlign: TextAlign.center,
            ),
          ),
        );
      },
    );
  }

  double? get _estimate {
    final weight = double.tryParse(_weight.text);
    final reps = int.tryParse(_reps.text);
    if (weight == null || !weight.isFinite || weight <= 0 || weight > 2000) {
      return null;
    }
    if (reps == null || reps < 1 || reps > 100) return null;
    return estimateOneRepMax(weight, reps);
  }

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
      _friendlyFeedback(),
      const SizedBox(height: 12),
      Panel(child: Text('${_exercise.name}\n${entryLabel(_saved!)}')),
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
      if (widget.entry == null) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          key: const Key('record-another'),
          onPressed: _recordAnother,
          child: const Text('Record another'),
        ),
      ],
    ],
  );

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
              children: _saved != null
                  ? [_confirmation()]
                  : [
                      Text(
                        _exercise.name,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text('${_exercise.category} · ${_exercise.equipment}'),
                      const SizedBox(height: 20),
                      _lastTime(),
                      const SectionLabel('Today’s performance'),
                      _field(
                        name: 'weight',
                        label: 'Weight (lb)',
                        controller: _weight,
                        maximum: 2000,
                        decimal: true,
                      ),
                      _field(
                        name: 'sets',
                        label: 'Sets',
                        controller: _sets,
                        maximum: 50,
                      ),
                      _field(
                        name: 'reps',
                        label: 'Reps per set',
                        controller: _reps,
                        maximum: 100,
                      ),
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Estimated 1RM: ${_estimate == null ? '—' : '${numberLabel(_estimate!)} lb'}',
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
                        child: Text(_busy ? 'Saving…' : 'Save entry'),
                      ),
                    ],
            ),
          ),
        );
}
