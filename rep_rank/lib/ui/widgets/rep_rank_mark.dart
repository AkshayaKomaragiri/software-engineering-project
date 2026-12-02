import 'package:material_ui/material_ui.dart';

import '../../theme/rep_rank_theme.dart';

class RepRankMark extends StatelessWidget {
  const RepRankMark({super.key, this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) {
    final height = large ? 22.0 : 18.0;
    final width = large ? 5.0 : 4.0;
    return ExcludeSemantics(
      child: SizedBox(
        width: width * 3 + 4,
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _bar(width, height * 0.45, RepRankPalette.of(context).ink),
            const SizedBox(width: 2),
            _bar(width, height * 0.70, RepRankPalette.of(context).ink),
            const SizedBox(width: 2),
            _bar(width, height, RepRankPalette.of(context).accent),
          ],
        ),
      ),
    );
  }

  Widget _bar(double width, double height, Color color) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(1.5),
    ),
  );
}
