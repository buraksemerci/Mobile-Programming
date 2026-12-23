import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/halo.dart';

/// The words of the narrator, on a strip of paper.
class Caption extends StatelessWidget {
  const Caption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: FbdColors.raised,
      border: Border.all(color: FbdColors.ink, width: 3),
    ),
    child: Text(
      text,
      style: FbdText.titleM.copyWith(fontSize: 17, color: FbdColors.ink),
    ),
  );
}

/// What somebody says. The tail points to [tail], in parts of the bubble.
class Bubble extends StatelessWidget {
  const Bubble(this.text, {super.key, required this.tail});

  final String text;
  final Offset tail;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubblePainter(tail),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: FbdText.titleM.copyWith(
          fontSize: 23,
          height: 1.15,
          color: FbdColors.ink,
        ),
      ),
    ),
  );
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.tail);

  final Offset tail;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final tip = Offset(tail.dx * size.width, tail.dy * size.height);
    final way = tip - c;
    final side = Offset(-way.dy, way.dx) / way.distance * 13;
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(size.height * .42),
        ),
      ),
      Path()..addPolygon([c + side, tip, c - side], true),
    );
    canvas
      ..drawPath(shape, Paint()..color = FbdColors.raised)
      ..drawPath(
        shape,
        Paint()
          ..color = FbdColors.ink
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 4,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) => oldDelegate.tail != tail;
}

/// A noise, slanted and loud.
class Noise extends StatelessWidget {
  const Noise(this.text, {super.key, this.size = 64, this.angle = -.14});

  final String text;
  final double size, angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: Text(
      text,
      style: outlined(
        FbdText.titleL.copyWith(
          fontSize: size,
          height: 1.1,
          color: FbdColors.coinLight,
        ),
        width: size * .2,
      ),
    ),
  );
}
