import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/haptics.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';

/// The ticket into a match. Tapping it tears off the stub.
class PlayTicket extends StatefulWidget {
  const PlayTicket({
    super.key,
    required this.number,
    required this.onTorn,
    this.height = 128,
  });

  final int number;
  final double height;

  /// Called once the stub is gone; the ticket is whole again afterwards.
  final Future<void> Function() onTorn;

  @override
  State<PlayTicket> createState() => _PlayTicketState();
}

class _PlayTicketState extends State<PlayTicket>
    with SingleTickerProviderStateMixin {
  static const _stubWidth = 84.0, _lip = 7.0;

  /// How long the paper holds before it gives, as a share of the tear.
  static const _gives = .42;

  late final _tear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void dispose() {
    _tear.dispose();
    super.dispose();
  }

  /// The two halves are pulled apart; the paper holds, trembles and tears
  /// along the perforation, and both halves fly off to their sides. The
  /// match opens as it tears; the ticket is whole again on the way back.
  Future<void> _play() async {
    if (_tear.value > 0) return;
    final tearing = _tear.forward().orCancel.catchError((_) {});
    for (final ms in [0, 110, 220, 310]) {
      Future<void>.delayed(Duration(milliseconds: ms), () {
        if (mounted && _tear.isAnimating) Haptics.light();
      });
    }
    await Future<void>.delayed(Duration(milliseconds: (900 * _gives).round()));
    if (!mounted) return;
    Haptics.heavy();
    await widget.onTorn();
    await tearing;
    if (mounted) _tear.value = 0;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.text.play,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: _play,
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: _tear,
          builder: (context, _) {
            final t = _tear.value;
            final isTorn = t >= _gives;
            // Pulled: a few pixels, harder and harder, with a tremble.
            final hold = (t / _gives).clamp(0.0, 1.0);
            final pull = 7 * Curves.easeOutCubic.transform(hold);
            final tremble = isTorn ? 0.0 : sin(t * 140) * 1.6 * hold;
            // Torn: both halves fly off, turning.
            final fly = Curves.easeInCubic.transform(
              ((t - _gives) / (1 - _gives)).clamp(0.0, 1.0),
            );
            final width = MediaQuery.sizeOf(context).width;
            return Row(
              children: [
                Expanded(
                  child: Transform.translate(
                    offset: Offset(-pull - fly * width, tremble + fly * 40),
                    child: Transform.rotate(
                      angle: -.22 * fly + tremble * .004,
                      child: ClipPath(
                        clipper: _Notches(isRight: true, isTorn: isTorn),
                        child: _main(context.text),
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(pull + fly * width * .7, -tremble + fly * 60),
                  child: Transform.rotate(
                    angle: .4 * fly - tremble * .004,
                    child: ClipPath(
                      clipper: _Notches(isRight: false, isTorn: isTorn),
                      child: _stub(context.text),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _main(AppText text) => CustomPaint(
    painter: const SlabPainter(FbdColors.accent, lip: _lip),
    foregroundPainter: const _Frame(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12 + _lip),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text.play,
            // Pressed into the paper, not outlined: it lies on one colour.
            style: FbdText.titleL.copyWith(
              fontSize: widget.height * .54,
              letterSpacing: 5,
              color: FbdColors.paper,
              shadows: const [
                Shadow(color: Color(0xFF76190F), offset: Offset(0, 3)),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _stub(AppText text) => SizedBox(
    width: _stubWidth,
    child: CustomPaint(
      painter: const SlabPainter(FbdColors.accent, lip: _lip),
      foregroundPainter: const _Perforation(),
      child: Padding(
        padding: const EdgeInsets.only(bottom: _lip),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              text.ticketNumber,
              style: FbdText.labelM.copyWith(color: FbdColors.paper),
            ),
            Text(
              '${widget.number}',
              style: FbdText.titleL.copyWith(color: FbdColors.paper),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The thin printed frame of a ticket.
class _Frame extends CustomPainter {
  const _Frame();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromLTRB(9, 9, size.width - 14, size.height - 15),
    Paint()
      ..color = FbdColors.paper.withValues(alpha: .45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5,
  );

  @override
  bool shouldRepaint(_Frame oldDelegate) => false;
}

/// Half a hole at both ends of the tear line; once torn, the edge along it
/// is ragged, the teeth of one half fitting the other.
class _Notches extends CustomClipper<Path> {
  const _Notches({required this.isRight, this.isTorn = false});

  final bool isRight;
  final bool isTorn;

  @override
  Path getClip(Size size) {
    final x = isRight ? size.width : 0.0;
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: 10))
      ..addOval(Rect.fromCircle(center: Offset(x, size.height), radius: 10));
    var paper = Path()..addRect(Offset.zero & size);
    if (isTorn) {
      // Teeth of 3 to 6 px, the same on both halves.
      final rag = Path()..moveTo(x, 0);
      var y = 0.0, k = 0;
      while (y < size.height) {
        y = min(size.height, y + 5 + (k * 7) % 5);
        final depth = 2.0 + (k * 13) % 4;
        rag.lineTo(x + (k.isEven ? -depth : depth), y);
        k++;
      }
      rag
        ..lineTo(x + (isRight ? 20 : -20), size.height)
        ..lineTo(x + (isRight ? 20 : -20), 0)
        ..close();
      paper = Path.combine(PathOperation.difference, paper, rag);
    }
    return Path.combine(PathOperation.difference, paper, holes);
  }

  @override
  bool shouldReclip(_Notches oldClipper) => oldClipper.isTorn != isTorn;
}

class _Perforation extends CustomPainter {
  const _Perforation();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = FbdColors.paper
      ..strokeWidth = 4;
    for (var y = 16.0; y < size.height - 14; y += 11) {
      canvas.drawLine(Offset(0, y), Offset(0, y + 5), paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => false;
}
