import 'package:material_ui/material_ui.dart';

import '../../components/service_contracts.dart';
import '../../domain/exercise_progress.dart';
import '../../domain/models.dart';
import '../widgets/common.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.services});

  final WorkoutUiServices services;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late Future<Map<String, List<ProgressPoint>>> _progress;
  late SyncState _syncState;
  String? _exerciseId;

  @override
  void initState() {
    super.initState();
    final services = widget.services;
    _progress = _load();
    _syncState = services.sync.status.state;
    services.logging.addListener(_reload);
    services.sync.addListener(_syncChanged);
  }

  @override
  void dispose() {
    widget.services.logging.removeListener(_reload);
    widget.services.sync.removeListener(_syncChanged);
    super.dispose();
  }

  Future<Map<String, List<ProgressPoint>>> _load() async {
    final services = widget.services;
    final sessions = await services.guard(services.logging.history);
    return dailyExerciseProgress(sessions);
  }

  void _reload() {
    if (mounted && widget.services.isActive) {
      final progress = _load();
      setState(() {
        _progress = progress;
      });
    }
  }

  void _syncChanged() {
    final previous = _syncState;
    _syncState = widget.services.sync.status.state;
    if (previous == SyncState.syncing && _syncState != previous) _reload();
  }

  @override
  Widget build(BuildContext context) =>
      FutureContent<Map<String, List<ProgressPoint>>>(
        future: _progress,
        services: widget.services,
        onRetry: _reload,
        builder: _buildProgress,
      );

  Widget _buildProgress(Map<String, List<ProgressPoint>> progress) {
    final catalog = widget.services.catalog;
    final exerciseIds = progress.keys.toList()
      ..sort((a, b) => catalog.nameOf(a).compareTo(catalog.nameOf(b)));
    if (exerciseIds.isEmpty) {
      return const ContentWidth(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Panel(child: Text('Record an exercise to see your progress.')),
        ),
      );
    }
    final selected = progress.containsKey(_exerciseId)
        ? _exerciseId!
        : exerciseIds.first;
    final points = progress[selected]!;
    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButton<String>(
            isExpanded: true,
            value: selected,
            onChanged: (id) => setState(() => _exerciseId = id),
            items: [
              for (final id in exerciseIds)
                DropdownMenuItem(value: id, child: Text(catalog.nameOf(id))),
            ],
          ),
          const SizedBox(height: 16),
          Panel(child: _ProgressChart(points: points)),
          const SizedBox(height: 8),
          ExpansionTile(
            key: PageStorageKey(selected),
            title: const Text('Daily estimates'),
            children: [
              for (final point in points.reversed)
                ListTile(
                  title: Text(dateLabel(point.date)),
                  trailing: Text('${numberLabel(point.estimate)} lb'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressChart extends StatelessWidget {
  const _ProgressChart({required this.points});

  final List<ProgressPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final peak = points
        .map((point) => point.estimate)
        .reduce((a, b) => a > b ? a : b);
    final step = (peak / 40).ceil().clamp(1, double.infinity) * 10.0;
    final ceiling = 4 * step;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Estimated 1RM (lb)', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        SizedBox(
          height: 184,
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var tick = 4; tick >= 0; tick--)
                    Text(
                      numberLabel(tick * step),
                      style: theme.textTheme.labelSmall,
                    ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: CustomPaint(
                    painter: _ProgressPlot(
                      points,
                      ceiling,
                      theme.colorScheme.primary,
                      theme.dividerColor,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (points.length == 1)
          Text(dateLabel(points.single.date), textAlign: TextAlign.center)
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(dateLabel(points.first.date))),
              Flexible(
                child: Text(
                  dateLabel(points.last.date),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _ProgressPlot extends CustomPainter {
  const _ProgressPlot(
    this.points,
    this.ceiling,
    this.lineColor,
    this.gridColor,
  );

  final List<ProgressPoint> points;
  final double ceiling;
  final Color lineColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = gridColor;
    for (var tick = 0; tick <= 4; tick++) {
      final y = size.height * tick / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final offsets = _offsets(size);
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..isAntiAlias = true;
    for (var i = 1; i < offsets.length; i++) {
      canvas.drawLine(offsets[i - 1], offsets[i], line);
    }
    for (final offset in offsets) {
      canvas.drawCircle(offset, 3, line);
    }
  }

  List<Offset> _offsets(Size size) {
    final first = points.first.date;
    final span = points.last.date.difference(first).inDays;
    return [
      for (final point in points)
        Offset(
          span == 0
              ? size.width / 2
              : 4 +
                    (size.width - 8) *
                        point.date.difference(first).inDays /
                        span,
          size.height * (1 - point.estimate / ceiling),
        ),
    ];
  }

  @override
  bool shouldRepaint(_ProgressPlot oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.ceiling != ceiling ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.gridColor != gridColor;
}
