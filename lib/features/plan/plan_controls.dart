import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/theme.dart';
import '../../app/widgets/score_board.dart';
import '../../core/models/formation.dart';
import '../../core/models/tactic.dart';
import '../match/pitch_painter.dart';

/// Wraps [path] in the colour of what it sits on, with a thin light edge, as
/// the board wraps the crests: ink on an ink bar, red on a red button.
void wrapPath(Canvas canvas, Path path, Color around) => canvas
  ..drawPath(
    path,
    Paint()
      ..color = around
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeJoin = StrokeJoin.round,
  )
  ..drawPath(
    path,
    Paint()
      ..color = FbdColors.paper
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.round,
  );

final _outline = Paint()
  ..color = FbdColors.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = 2.5
  ..strokeJoin = StrokeJoin.round;

/// An ink bar with one option at a time: an object and a word that stick out
/// of it, and a red arrow at each end. A swipe does the same as the arrows;
/// after the last option comes the first again.
class ChoiceBar<T> extends StatefulWidget {
  const ChoiceBar({
    super.key,
    required this.name,
    required this.options,
    required this.value,
    required this.label,
    required this.content,
    required this.onChanged,
  });

  /// Names the arrows, as `name-previous` and `name-next`.
  final String name;
  final List<T> options;
  final T value;
  final String Function(T option) label;
  final Widget Function(T option) content;

  /// Null while nothing may be changed.
  final ValueChanged<T>? onChanged;

  @override
  State<ChoiceBar<T>> createState() => _ChoiceBarState<T>();
}

class _ChoiceBarState<T> extends State<ChoiceBar<T>> {
  int _direction = 1;

  T _next(int direction) =>
      widget.options[(widget.options.indexOf(widget.value) + direction) %
          widget.options.length];

  void _step(int direction) {
    final onChanged = widget.onChanged;
    if (onChanged == null) return;
    Haptics.select();
    setState(() => _direction = direction);
    onChanged(_next(direction));
  }

  @override
  Widget build(BuildContext context) => Semantics(
    value: widget.label(widget.value),
    increasedValue: widget.label(_next(1)),
    decreasedValue: widget.label(_next(-1)),
    onIncrease: widget.onChanged == null ? null : () => _step(1),
    onDecrease: widget.onChanged == null ? null : () => _step(-1),
    excludeSemantics: true,
    child: GestureDetector(
      onHorizontalDragEnd: (details) {
        final speed = details.primaryVelocity ?? 0;
        if (speed.abs() > 100) _step(speed < 0 ? 1 : -1);
      },
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          const Positioned(
            left: 8,
            right: 8,
            top: 2,
            bottom: 2,
            child: ColoredBox(color: FbdColors.ink),
          ),
          Positioned(
            left: 30,
            right: 30,
            top: -10,
            bottom: -10,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) {
                final isNew = child.key == ValueKey(widget.value);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset((isNew ? _direction : -_direction) * .4, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(widget.value),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: widget.content(widget.value),
                  ),
                ),
              ),
            ),
          ),
          for (final direction in [-1, 1])
            Positioned(
              left: direction < 0 ? 0 : null,
              right: direction > 0 ? 0 : null,
              top: -8,
              bottom: -8,
              width: 34,
              child: GestureDetector(
                key: ValueKey(
                  '${widget.name}-${direction < 0 ? 'previous' : 'next'}',
                ),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onChanged == null ? null : () => _step(direction),
                child: Center(
                  child: CustomPaint(
                    size: const Size(14, 28),
                    painter: _Arrow(
                      left: direction < 0,
                      isOn: widget.onChanged != null,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Arrow extends CustomPainter {
  const _Arrow({required this.left, required this.isOn});

  final bool left;
  final bool isOn;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final path = left
        ? (Path()
            ..moveTo(w, 0)
            ..lineTo(0, h / 2)
            ..lineTo(w, h)
            ..close())
        : (Path()
            ..moveTo(0, 0)
            ..lineTo(w, h / 2)
            ..lineTo(0, h)
            ..close());
    wrapPath(c, path, FbdColors.ink);
    c
      ..drawPath(
        path,
        Paint()..color = isOn ? FbdColors.accent : FbdColors.disabledText,
      )
      ..drawPath(path, _outline);
  }

  @override
  bool shouldRepaint(_Arrow oldDelegate) => oldDelegate.isOn != isOn;
}

/// A formation as a small pitch with its players: the keeper at the bottom,
/// then each line.
class FormationShape extends StatelessWidget {
  const FormationShape(this.formation, {super.key});

  final Formation formation;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      CustomPaint(size: const Size(34, 48), painter: _ShapePainter(formation)),
      OutlinedNumber(formation.label, size: 28, outline: 8),
    ],
  );
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.formation);

  final Formation formation;

  @override
  void paint(Canvas c, Size z) {
    final r = Offset.zero & z;
    wrapPath(c, Path()..addRect(r), FbdColors.ink);
    c.drawRect(r, Paint()..color = const Color(0xFF2E6B4A));
    final line = Paint()
      ..color = const Color(0x99FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    c
      ..drawRect(r.deflate(2), line)
      ..drawLine(
        Offset(r.left + 2, r.center.dy),
        Offset(r.right - 2, r.center.dy),
        line,
      );
    final rows = [
      1,
      for (final part in formation.label.split('-')) int.parse(part),
    ];
    for (final (i, n) in rows.indexed) {
      final y = r.bottom - (i + .5) * r.height / rows.length;
      for (var k = 0; k < n; k++) {
        final at = Offset(r.left + r.width * (k + 1) / (n + 1), y);
        c
          ..drawCircle(at, 3, Paint()..color = FbdColors.paper)
          ..drawCircle(
            at,
            3,
            Paint()
              ..color = FbdColors.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
      }
    }
    c.drawRect(r, _outline);
  }

  @override
  bool shouldRepaint(_ShapePainter oldDelegate) =>
      oldDelegate.formation != formation;
}

/// A tactic as its object, its name and how well it suits the players.
class TacticBadge extends StatelessWidget {
  const TacticBadge(
    this.tactic, {
    super.key,
    required this.name,
    required this.fit,
    required this.maxFit,
  });

  final Tactic tactic;
  final String name;
  final int fit;
  final int maxFit;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      CustomPaint(size: const Size(34, 48), painter: _TacticPainter(tactic)),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            name.toUpperCase(),
            style: FbdText.labelS.copyWith(
              color: FbdColors.paper,
              fontSize: 12,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              for (var i = 0; i < maxFit; i++)
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < fit ? FbdColors.tierGold : null,
                    border: Border.all(color: FbdColors.paper, width: 1.2),
                  ),
                ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _TacticPainter extends CustomPainter {
  const _TacticPainter(this.tactic);

  final Tactic tactic;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    switch (tactic) {
      case Tactic.counter:
        // A bolt: a fast break.
        final path = Path()
          ..moveTo(.62 * w, 0)
          ..lineTo(.12 * w, .58 * h)
          ..lineTo(.46 * w, .58 * h)
          ..lineTo(.34 * w, h)
          ..lineTo(.9 * w, .36 * h)
          ..lineTo(.54 * w, .36 * h)
          ..close();
        wrapPath(c, path, FbdColors.ink);
        c
          ..drawPath(path, Paint()..color = FbdColors.tierGold)
          ..drawPath(path, _outline);
      case Tactic.press:
        // Three arrow heads pushing forward.
        for (var k = 0; k < 3; k++) {
          final top = h * (.06 + k * .28);
          final path = Path()
            ..moveTo(.08 * w, top + .3 * h)
            ..lineTo(.5 * w, top)
            ..lineTo(.92 * w, top + .3 * h)
            ..lineTo(.92 * w, top + .44 * h)
            ..lineTo(.5 * w, top + .14 * h)
            ..lineTo(.08 * w, top + .44 * h)
            ..close();
          wrapPath(c, path, FbdColors.ink);
        }
        for (var k = 0; k < 3; k++) {
          final top = h * (.06 + k * .28);
          final path = Path()
            ..moveTo(.08 * w, top + .3 * h)
            ..lineTo(.5 * w, top)
            ..lineTo(.92 * w, top + .3 * h)
            ..lineTo(.92 * w, top + .44 * h)
            ..lineTo(.5 * w, top + .14 * h)
            ..lineTo(.08 * w, top + .44 * h)
            ..close();
          c
            ..drawPath(
              path,
              Paint()..color = k == 0 ? FbdColors.accent : FbdColors.tierGold,
            )
            ..drawPath(path, _outline);
        }
      case Tactic.possession:
        // The ball, kept, with the arrows going round it.
        final o = Offset(w / 2, h / 2), r = w * .3;
        final ring = Rect.fromCircle(center: o, radius: w * .46);
        wrapPath(c, Path()..addOval(ring), FbdColors.ink);
        c.drawOval(ring, Paint()..color = FbdColors.ink);
        final arc = Paint()
          ..color = FbdColors.tierGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        for (final start in [-pi / 2, pi / 2]) {
          final rect = Rect.fromCircle(center: o, radius: w * .4);
          c.drawArc(rect, start + .25, pi - .7, false, arc);
          final end = start + pi - .45;
          final tip = o + Offset(cos(end), sin(end)) * w * .4;
          final along = Offset(-sin(end), cos(end));
          final out = Offset(cos(end), sin(end));
          c.drawPath(
            Path()
              ..moveTo(tip.dx + along.dx * 5, tip.dy + along.dy * 5)
              ..lineTo(tip.dx + out.dx * 4, tip.dy + out.dy * 4)
              ..lineTo(tip.dx - out.dx * 4, tip.dy - out.dy * 4)
              ..close(),
            Paint()..color = FbdColors.tierGold,
          );
        }
        paintBall(c, o, r, .4);
    }
  }

  @override
  bool shouldRepaint(_TacticPainter oldDelegate) =>
      oldDelegate.tactic != tactic;
}

/// The red button that locks the plan: the referee's whistle sticks out of
/// it and blows when it is pressed.
class ReadyButton extends StatefulWidget {
  const ReadyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isCompact = false,
  });

  final String label;

  /// Null once the plan is locked.
  final VoidCallback? onPressed;

  /// Beside the all-out switch at half time: a smaller whistle.
  final bool isCompact;

  @override
  State<ReadyButton> createState() => _ReadyButtonState();
}

class _ReadyButtonState extends State<ReadyButton>
    with SingleTickerProviderStateMixin {
  late final _blow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void dispose() {
    _blow.dispose();
    super.dispose();
  }

  Future<void> _press() async {
    final onPressed = widget.onPressed;
    if (onPressed == null || _blow.isAnimating) return;
    _blow.forward(from: 0);
    // The whistle is heard before the screen clears.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (mounted) onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final whistle = widget.isCompact ? 58.0 : 74.0;
    final side = widget.isCompact ? 44.0 : 62.0;
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _press,
        child: AnimatedBuilder(
          animation: _blow,
          builder: (context, _) {
            final u = _blow.value;
            // Pressed down, then back; the whistle pops and sways.
            final down = sin(pi * min(1, u * 2.5)) * 3;
            final pop = u == 0 ? 1.0 : 1 + .25 * sin(pi * min(1, u * 1.6));
            return Transform.translate(
              offset: Offset(0, down),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Positioned.fill(
                    child: ColoredBox(color: FbdColors.accent),
                  ),
                  Positioned(
                    left: side,
                    right: side,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: OutlinedNumber(
                          widget.label.toUpperCase(),
                          size: 26,
                          outline: 7,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: widget.isCompact ? -4 : -6,
                    top: widget.isCompact ? -10 : -14,
                    child: Transform.rotate(
                      angle: -.18 + (u > 0 && u < 1 ? sin(u * 30) * .08 : 0),
                      child: Transform.scale(
                        scale: pop,
                        child: CustomPaint(
                          size: Size.square(whistle),
                          painter: _WhistlePainter(
                            blow: u > .15 && u < .9 ? (u - .15) * 4 : 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WhistlePainter extends CustomPainter {
  const _WhistlePainter({required this.blow});

  final double blow;

  @override
  void paint(Canvas c, Size z) {
    final at = z.center(Offset.zero);
    // The button's red goes round the whistle.
    c.saveLayer(
      null,
      Paint()
        ..colorFilter = const ColorFilter.mode(
          FbdColors.accent,
          BlendMode.srcIn,
        ),
    );
    for (var k = 0; k < 8; k++) {
      final a = k * pi / 4;
      paintWhistle(c, at + Offset(cos(a), sin(a)) * 4, z.width);
    }
    c.restore();
    paintWhistle(c, at, z.width, blow: blow);
  }

  @override
  bool shouldRepaint(_WhistlePainter oldDelegate) => oldDelegate.blow != blow;
}

/// The half-time switch to go all out: a flame that burns red when it is on.
class AllOutSwitch extends StatelessWidget {
  const AllOutSwitch({
    super.key,
    required this.label,
    required this.isOn,
    required this.onTap,
  });

  final String label;
  final bool isOn;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colour = isOn ? FbdColors.accent : FbdColors.ink;
    return Semantics(
      toggled: isOn,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                Haptics.select();
                onTap!();
              },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                color: colour,
              ),
            ),
            Positioned(
              left: 38,
              right: 38,
              top: 0,
              bottom: 0,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: OutlinedNumber(
                    label.toUpperCase(),
                    size: 22,
                    outline: 6,
                    color: isOn ? FbdColors.paper : FbdColors.disabledText,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 4,
              top: -8,
              child: CustomPaint(
                size: const Size(30, 42),
                painter: _FlamePainter(isOn: isOn),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter({required this.isOn});

  final bool isOn;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final path = Path()
      ..moveTo(.5 * w, 0)
      ..cubicTo(.85 * w, .3 * h, w, .6 * h, .82 * w, .85 * h)
      ..quadraticBezierTo(.5 * w, 1.05 * h, .18 * w, .85 * h)
      ..cubicTo(0, .6 * h, .2 * w, .45 * h, .32 * w, .3 * h)
      ..quadraticBezierTo(.38 * w, .5 * h, .45 * w, .52 * h)
      ..quadraticBezierTo(.42 * w, .2 * h, .5 * w, 0)
      ..close();
    wrapPath(c, path, isOn ? FbdColors.accent : FbdColors.ink);
    c.drawPath(
      path,
      Paint()..color = isOn ? FbdColors.tierGold : FbdColors.disabledFill,
    );
    final inner = Path()
      ..moveTo(.5 * w, .45 * h)
      ..cubicTo(.7 * w, .6 * h, .72 * w, .8 * h, .5 * w, .9 * h)
      ..cubicTo(.3 * w, .8 * h, .32 * w, .62 * h, .5 * w, .45 * h)
      ..close();
    c
      ..drawPath(
        inner,
        Paint()..color = isOn ? FbdColors.coinLight : FbdColors.raised,
      )
      ..drawPath(path, _outline);
  }

  @override
  bool shouldRepaint(_FlamePainter oldDelegate) => oldDelegate.isOn != isOn;
}
