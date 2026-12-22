import 'package:flutter/material.dart';

import '../theme.dart';
import 'pitch_lines.dart';

/// The table top: a football pitch printed on paper, with mown stripes, the
/// markings of the match pitch and the same small dots as its grass.
class TableSurface extends StatelessWidget {
  const TableSurface({super.key, this.area, this.inset = 8});

  /// Where the pitch is printed; null for the whole screen. Outside it the
  /// table is plain paper.
  final Rect? area;

  /// How far the touchlines lie inside [area].
  final double inset;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _PitchPainter(area, inset),
      size: Size.infinite,
      isComplex: true,
      willChange: area != null,
    ),
  );
}

class _PitchPainter extends CustomPainter {
  const _PitchPainter(this.area, this.inset);

  final Rect? area;
  final double inset;

  @override
  void paint(Canvas canvas, Size screen) {
    canvas.drawRect(Offset.zero & screen, Paint()..color = FbdColors.paper);
    final area = this.area ?? Offset.zero & screen;
    final field = area.deflate(inset);
    canvas
      ..save()
      ..clipRect(area);
    // Ten stripes over the field, as on the match pitch, and on past its ends.
    final stripe = Paint()..color = FbdColors.sunken;
    final height = field.height / 10;
    for (var k = -2; k < 12; k += 2) {
      canvas.drawRect(
        Rect.fromLTWH(area.left, field.top + k * height, area.width, height),
        stripe,
      );
    }
    paintPitchDots(canvas, area, FbdColors.ink.withValues(alpha: 0.13));
    paintPitchLines(canvas, field, FbdColors.ink.withValues(alpha: 0.16));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PitchPainter oldDelegate) =>
      oldDelegate.area != area || oldDelegate.inset != inset;
}
