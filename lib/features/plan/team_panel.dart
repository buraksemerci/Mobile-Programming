import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/score_board.dart';
import '../../core/sim/team_score.dart';
import 'panel_icons.dart';

/// How strong the team is and where that comes from: the total in a red
/// medallion, then the players on a shirt, the chemistry in a tube and the
/// tactic on a clipboard, each number by its own object. The ink bar wraps
/// round them as the board round its score. The numbers run to their new
/// value with every change.
class TeamPanel extends StatelessWidget {
  const TeamPanel(this.score, {super.key, required this.kit});

  static const height = 84.0;
  static const _medal = 64.0;

  /// Where the chemistry stands in a panel at [rect].
  static Offset chemistryIn(Rect rect) =>
      Offset(rect.left + _medal + (rect.width - _medal) / 2, rect.center.dy);

  final TeamScore score;
  final Kit kit;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    Widget part(
      PanelIcon icon,
      double value,
      String label, {
      required Size size,
      bool isBonus = false,
    }) => Semantics(
      label: '$label ${value.toStringAsFixed(1)}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          CustomPaint(
            size: size,
            painter: PanelIconPainter(
              icon,
              kit: kit,
              fill:
                  (score.chemistry /
                          (TeamScore.maxBonds * TeamScore.bondWeight))
                      .clamp(0.08, 1.0),
            ),
          ),
          _Number(
            value,
            isBonus: isBonus,
            color: isBonus ? FbdColors.tierGold : FbdColors.paper,
            size: 26,
          ),
        ],
      ),
    );

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 6,
            right: 0,
            top: 20,
            height: 44,
            child: InkBar(),
          ),
          Positioned(
            left: 0,
            top: 42 - _medal / 2,
            width: _medal,
            height: _medal,
            child: CustomPaint(
              painter: const MedalPainter(),
              child: Center(
                child: _Number(
                  score.average + score.chemistry + score.tactic,
                  color: FbdColors.paper,
                  size: 23,
                ),
              ),
            ),
          ),
          Positioned(
            left: _medal,
            right: 4,
            top: 0,
            bottom: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                part(
                  PanelIcon.shirt,
                  score.average,
                  text.partPlayers,
                  size: const Size(46, 44),
                ),
                part(
                  PanelIcon.tube,
                  score.chemistry,
                  text.partChemistry,
                  size: const Size(30, 46),
                  isBonus: true,
                ),
                part(
                  PanelIcon.clipboard,
                  score.tactic,
                  text.partTactic,
                  size: const Size(40, 48),
                  isBonus: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Counts to [value] and jumps a little on the way.
class _Number extends StatefulWidget {
  const _Number(
    this.value, {
    required this.color,
    required this.size,
    this.isBonus = false,
  });

  final double value;
  final Color color;
  final double size;
  final bool isBonus;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: 1,
  );
  late double _from = widget.value;

  double get _shown => _from + (widget.value - _from) * _run.value;

  @override
  void didUpdateWidget(_Number old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    _from = _from + (old.value - _from) * _run.value;
    if (MediaQuery.disableAnimationsOf(context)) {
      _run.value = 1;
    } else {
      _run.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, _) {
      final jump = 4 * _run.value * (1 - _run.value);
      final text = _shown.toStringAsFixed(1);
      return Transform.scale(
        scale: 1 + 0.25 * jump,
        child: OutlinedNumber(
          widget.isBonus && _shown >= 0 ? '+$text' : text,
          size: widget.size,
          color: widget.color,
          outline: widget.size / 3.6,
        ),
      );
    },
  );
}
