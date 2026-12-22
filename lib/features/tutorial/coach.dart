import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/theme.dart';

/// Darkens the screen except for the parts the lesson is about, with a few
/// words next to them.
///
/// With [onTap] a tap anywhere moves on. Without it only the bright parts can
/// be touched, so the player has to do what the lesson asks.
class Coach extends StatefulWidget {
  const Coach({
    super.key,
    required this.text,
    required this.holes,
    this.onTap,
    this.onSkip,
  });

  final String text;
  final List<Rect> holes;
  final VoidCallback? onTap;
  final VoidCallback? onSkip;

  @override
  State<Coach> createState() => _CoachState();
}

class _CoachState extends State<Coach> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final bright = widget.holes.reduce((a, b) => a.expandToInclude(b));
      // The words go where there is more room.
      final isBelow = size.height - bright.bottom > bright.top;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.deferToChild,
              onTap: widget.onTap ?? () {},
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) => CustomPaint(
                  painter: _Spotlight(
                    holes: widget.holes,
                    pulse: _pulse.value,
                    takesAllTaps: widget.onTap != null,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: isBelow ? min(bright.bottom + 24, size.height - 140) : null,
            bottom: isBelow
                ? null
                : min(size.height - bright.top + 24, size.height - 140),
            child: IgnorePointer(
              child: Semantics(
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Text(
                      widget.text,
                      textAlign: TextAlign.center,
                      style: FbdText.titleL.copyWith(color: FbdColors.paper),
                    ),
                    if (widget.onTap != null)
                      FadeTransition(
                        opacity: _pulse,
                        child: Text(
                          context.text.tap,
                          style: FbdText.labelM.copyWith(
                            color: FbdColors.paper,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.onSkip case final onSkip?)
            Positioned(
              top: 0,
              left: 20,
              child: TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  foregroundColor: FbdColors.paper,
                  backgroundColor: FbdColors.ink,
                  shape: const RoundedRectangleBorder(),
                  minimumSize: const Size(72, 48),
                ),
                child: Text(context.text.skip, style: FbdText.button),
              ),
            ),
        ],
      );
    },
  );
}

class _Spotlight extends CustomPainter {
  const _Spotlight({
    required this.holes,
    required this.pulse,
    required this.takesAllTaps,
  });

  final List<Rect> holes;
  final double pulse;
  final bool takesAllTaps;

  @override
  void paint(Canvas canvas, Size size) {
    var dark = Path()
      // Beyond the table, up to the edges of the screen.
      ..addRect((Offset.zero & size).inflate(400));
    for (final hole in holes) {
      dark = Path.combine(
        PathOperation.difference,
        dark,
        Path()..addRect(hole.inflate(4)),
      );
    }
    canvas.drawPath(
      dark,
      Paint()..color = FbdColors.ink.withValues(alpha: 0.84),
    );
    final ring = Paint()
      ..color = FbdColors.tierGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    for (final hole in holes) {
      canvas.drawRect(hole.inflate(6 + 6 * pulse), ring);
    }
  }

  @override
  bool hitTest(Offset position) =>
      takesAllTaps || !holes.any((hole) => hole.inflate(4).contains(position));

  @override
  bool shouldRepaint(_Spotlight oldDelegate) =>
      oldDelegate.pulse != pulse || oldDelegate.holes != holes;
}
