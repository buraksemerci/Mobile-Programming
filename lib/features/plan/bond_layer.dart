import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/sim/team_score.dart';

/// Two neighbours who play better together, and where they stand.
typedef BondLine = ({Object key, Offset from, Offset to});

/// Dashed lines between players with chemistry, under their cards. A new line draws itself and
/// sends its points to the chemistry of the team.
class BondLayer extends StatefulWidget {
  const BondLayer({
    super.key,
    required this.lines,
    required this.target,
    required this.child,
  });

  final List<BondLine> lines;

  /// Where the points fly to.
  final Offset target;

  /// The cards; the points fly over them.
  final Widget child;

  @override
  State<BondLayer> createState() => _BondLayerState();
}

class _BondLayerState extends State<BondLayer>
    with SingleTickerProviderStateMixin {
  late final _arrival = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  Set<Object> _new = const {};

  /// How many of the new lines add points; beyond the limit they do not.
  int _counted = 0;

  @override
  void didUpdateWidget(BondLayer old) {
    super.didUpdateWidget(old);
    final before = {for (final line in old.lines) line.key};
    final now = {for (final line in widget.lines) line.key};
    if (before.length == now.length && before.containsAll(now)) return;
    _new = now.difference(before);
    _counted = max(
      0,
      min(now.length, TeamScore.maxBonds) -
          min(before.length, TeamScore.maxBonds),
    );
    if (_new.isEmpty || MediaQuery.disableAnimationsOf(context)) {
      _arrival.value = 1;
    } else {
      _arrival.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _arrival.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _arrival,
    child: widget.child,
    builder: (context, child) {
      final time = _arrival.value;
      // The cards move to their places first.
      final drawn = ((time - 0.25) / 0.3).clamp(0.0, 1.0);
      final flown = ((time - 0.45) / 0.55).clamp(0.0, 1.0);
      final added = [
        for (final line in widget.lines)
          if (_new.contains(line.key)) line,
      ];
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _DashPainter([
                  for (final line in widget.lines)
                    (line, _new.contains(line.key) ? drawn : 1.0),
                ]),
              ),
            ),
          ),
          Positioned.fill(child: child!),
          if (flown > 0 && flown < 1)
            for (final line in added.take(_counted)) _points(line, flown),
        ],
      );
    },
  );

  Widget _points(BondLine line, double progress) {
    final start = (line.from + line.to) / 2;
    final place = Offset.lerp(
      start,
      widget.target,
      Curves.easeInCubic.transform(progress),
    )!;
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: place, width: 48, height: 24),
      child: IgnorePointer(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: FbdColors.tierGold,
            border: Border.all(color: FbdColors.ink, width: 2),
          ),
          child: Text(
            '+${TeamScore.bondWeight}',
            style: FbdText.titleM.copyWith(
              fontSize: 14,
              height: 1.1,
              color: FbdColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.lines);

  static const _dash = 7.0;
  static const _gap = 5.0;

  /// Each line with how much of it is drawn, 0 to 1.
  final List<(BondLine, double)> lines;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = FbdColors.ink
      ..strokeWidth = 3;
    for (final (line, drawn) in lines) {
      final way = line.to - line.from;
      final step = way / way.distance;
      final length = way.distance * drawn;
      for (var at = 0.0; at < length; at += _dash + _gap) {
        canvas.drawLine(
          line.from + step * at,
          line.from + step * min(at + _dash, length),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => true;
}
