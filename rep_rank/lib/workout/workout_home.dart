import 'package:material_ui/material_ui.dart';

import 'components/service_contracts.dart';
import 'ui/screens/account_screen.dart';
import 'ui/screens/history_screen.dart';
import 'ui/screens/today_screen.dart';
import 'ui/widgets/common.dart';

export 'components/exercise/exercise_catalog.dart';
export 'components/service_contracts.dart';
export 'domain/models.dart';

/// The signed-in workout UI hosted inside AuthGate's account navigator.
///
/// Component owners inject the services and optional progress and deletion UI.
/// AuthGate owns authentication, privacy acceptance, route disposal and scope
/// cleanup. This shell does not create or dispose account resources.
class RepRankWorkoutHome extends StatefulWidget {
  const RepRankWorkoutHome({
    super.key,
    required this.services,
    this.progressBuilder,
    this.accountAction,
  });

  final WorkoutUiServices services;
  final WidgetBuilder? progressBuilder;
  final Widget? accountAction;

  @override
  State<RepRankWorkoutHome> createState() => _RepRankWorkoutHomeState();
}

class _RepRankWorkoutHomeState extends State<RepRankWorkoutHome> {
  int _selected = 0;
  static const _labels = ['Today', 'History', 'Progress', 'Account'];
  static const _icons = [
    Icons.fitness_center,
    Icons.history,
    Icons.show_chart,
    Icons.person_outline,
  ];

  @override
  void initState() {
    super.initState();
    _scheduleSync();
  }

  @override
  void didUpdateWidget(RepRankWorkoutHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services.scope == widget.services.scope) return;
    _selected = 0;
    _scheduleSync();
  }

  void _scheduleSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.services.isActive) requestSync(widget.services);
    });
  }

  void _select(int index) {
    if (widget.services.isActive) setState(() => _selected = index);
  }

  Widget _page() => switch (_selected) {
    0 => TodayScreen(services: widget.services),
    1 => HistoryScreen(services: widget.services),
    2 => widget.progressBuilder?.call(context) ?? const _ProgressSlot(),
    _ => AccountScreen(
      services: widget.services,
      accountAction: widget.accountAction,
    ),
  };

  @override
  Widget build(BuildContext context) {
    if (!widget.services.isActive) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        return Scaffold(
          appBar: AppBar(
            title: Text(_labels[_selected]),
            actions: const [
              Padding(
                padding: EdgeInsets.only(right: 20),
                child: Center(
                  child: Text(
                    'REP RANK',
                    style: TextStyle(fontSize: 12, letterSpacing: 2),
                  ),
                ),
              ),
            ],
          ),
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  scrollable: true,
                  selectedIndex: _selected,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: _select,
                  destinations: [
                    for (var index = 0; index < _labels.length; index++)
                      NavigationRailDestination(
                        icon: Icon(_icons[index]),
                        label: Text(_labels[index]),
                      ),
                  ],
                ),
              Expanded(child: _page()),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _selected,
                  onDestinationSelected: _select,
                  destinations: [
                    for (var index = 0; index < _labels.length; index++)
                      NavigationDestination(
                        icon: Icon(_icons[index]),
                        label: _labels[index],
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _ProgressSlot extends StatelessWidget {
  const _ProgressSlot();

  @override
  Widget build(BuildContext context) => const ContentWidth(
    child: SingleChildScrollView(
      padding: EdgeInsets.all(16),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.show_chart, size: 40),
            SizedBox(height: 16),
            Text('Progress is being connected'),
            SizedBox(height: 8),
            Text('Your recorded entries are available in History.'),
            SizedBox(height: 16),
            Text(
              'Estimated 1RM is an estimate from your logged lifts, not a fitness assessment.',
            ),
          ],
        ),
      ),
    ),
  );
}
