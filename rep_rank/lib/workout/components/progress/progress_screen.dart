import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'progress_service.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.service});

  final ProgressService service;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  List<String> _exercises = [];
  String? _selected;
  ProgressSummary? _summary;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final exercises = await widget.service.exercisesWithHistory();
      final selected = exercises.contains(_selected)
          ? _selected
          : (exercises.isEmpty ? null : exercises.first);

      final summary = selected == null
          ? null
          : await widget.service.summaryFor(selected);

      if (!mounted) return;
      setState(() {
        _exercises = exercises;
        _selected = selected;
        _summary = summary;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _choose(String exerciseId) async {
    setState(() {
      _selected = exerciseId;
      _loading = true;
      _failed = false;
    });

    try {
      final summary = await widget.service.summaryFor(exerciseId);
      if (!mounted || _selected != exerciseId) return;
      setState(() {
        _summary = summary;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  String _exerciseName(String id) {
    return id
        .split('_')
        .map((word) {
          if (word.isEmpty) return word;
          return '${word[0].toUpperCase()}${word.substring(1)}';
        })
        .join(' ');
  }

  String _date(DateTime value) => '${value.month}/${value.day}/${value.year}';

  Widget _stat(String label, String value) {
    return Expanded(
      child: Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Text(label, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              FittedBox(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_failed) {
      return Center(
        child: TextButton(
          onPressed: _load,
          child: const Text('Could not load progress. Retry'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (_exercises.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Text('No workout history yet.')),
            )
          else ...[
            const Text('Exercise'),
            DropdownButton<String>(
              value: _selected,
              isExpanded: true,
              items: [
                for (final id in _exercises)
                  DropdownMenuItem(value: id, child: Text(_exerciseName(id))),
              ],
              onChanged: (id) {
                if (id != null) _choose(id);
              },
            ),
            const SizedBox(height: 20),
            if (_summary == null)
              const Text('No progress data for this exercise.')
            else ...[
              Row(
                children: [
                  _stat(
                    'Latest',
                    '${_summary!.latest.estimatedOneRepMax.toStringAsFixed(1)} lb',
                  ),
                  _stat(
                    'Best',
                    '${_summary!.best.estimatedOneRepMax.toStringAsFixed(1)} lb',
                  ),
                  _stat(
                    'Change',
                    '${_summary!.changeSinceFirst >= 0 ? '+' : ''}${_summary!.changeSinceFirst.toStringAsFixed(1)} lb',
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Estimated 1RM',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                child: ProgressLineChart(points: _summary!.points),
              ),
              const SizedBox(height: 24),
              const Text(
                'By date',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              for (final point in _summary!.points.reversed)
                ListTile(
                  title: Text(_date(point.date)),
                  subtitle: Text(
                    '${point.entry.weight} lb, ${point.entry.sets} sets, ${point.entry.reps} reps',
                  ),
                  trailing: Text(
                    '${point.estimatedOneRepMax.toStringAsFixed(1)} lb',
                  ),
                ),
            ],
          ],
          const SizedBox(height: 20),
          const Text(
            'Estimated performance: an estimate from your logged lifts, not a fitness assessment.',
            style: TextStyle(color: Color(0xFF6B7078), fontSize: 12),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F4F0),
      appBar: AppBar(title: const Text('Progress')),
      body: _content(),
    );
  }
}

class ProgressLineChart extends StatelessWidget {
  const ProgressLineChart({super.key, required this.points});

  final List<ProgressPoint> points;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ProgressPainter(points),
      child: const SizedBox.expand(),
    );
  }
}

class _ProgressPainter extends CustomPainter {
  const _ProgressPainter(this.points);

  final List<ProgressPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final values = points.map((p) => p.estimatedOneRepMax).toList();
    final lowest = values.reduce(math.min);
    final highest = values.reduce(math.max);
    final range = math.max(highest - lowest, 1.0);

    const inset = 16.0;
    final width = math.max(size.width - inset * 2, 1.0);
    final height = math.max(size.height - inset * 2, 1.0);

    final grid = Paint()
      ..color = const Color(0xFFE2DFD9)
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final y = inset + height * i / 4;
      canvas.drawLine(Offset(inset, y), Offset(inset + width, y), grid);
    }

    final spots = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? inset + width / 2
          : inset + width * i / (values.length - 1);
      final y = inset + height * (highest - values[i]) / range;
      spots.add(Offset(x, y));
    }

    final line = Paint()
      ..color = const Color(0xFF9C3B26)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final path = Path()..moveTo(spots.first.dx, spots.first.dy);
    for (final spot in spots.skip(1)) {
      path.lineTo(spot.dx, spot.dy);
    }
    canvas.drawPath(path, line);

    final dot = Paint()..color = const Color(0xFF9C3B26);
    for (final spot in spots) {
      canvas.drawCircle(spot, 4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressPainter oldDelegate) => true;
}
