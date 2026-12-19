import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// The table top: a football pitch printed on paper, with mown stripes, the
/// pitch lines and halftone dots that thicken towards both ends.
class TableSurface extends StatelessWidget {
  const TableSurface({super.key});

  @override
  Widget build(BuildContext context) => const RepaintBoundary(
    child: CustomPaint(
      painter: _PitchPainter(),
      size: Size.infinite,
      isComplex: true,
    ),
  );
}

class _PitchPainter extends CustomPainter {
  const _PitchPainter();

  static const _stripes = 10;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = FbdColors.paper);

    final stripeHeight = size.height / _stripes;
    final stripe = Paint()..color = FbdColors.sunken;
    for (var i = 0; i < _stripes; i += 2) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripeHeight, size.width, stripeHeight),
        stripe,
      );
    }

    _halftone(canvas, size);

    final line = Paint()
      ..color = FbdColors.ink.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final field = (Offset.zero & size).deflate(8);
    final center = field.center;
    final boxWidth = field.width * 0.72;
    canvas
      ..drawRect(field, line)
      ..drawLine(field.centerLeft, field.centerRight, line)
      ..drawCircle(center, field.width * 0.46, line);
    for (final isTop in [true, false]) {
      final depth = field.height * 0.19;
      final edge = isTop ? field.top : field.bottom - depth;
      canvas.drawRect(
        Rect.fromLTWH(center.dx - boxWidth / 2, edge, boxWidth, depth),
        line,
      );
      final arc = Rect.fromCircle(
        center: Offset(
          center.dx,
          isTop ? field.top + depth * 0.72 : field.bottom - depth * 0.72,
        ),
        radius: depth * 0.5,
      );
      // Only the part of the circle outside the penalty area.
      const half = 0.977;
      canvas.drawArc(
        arc,
        (isTop ? pi / 2 : -pi / 2) - half,
        half * 2,
        false,
        line,
      );
    }
  }

  void _halftone(Canvas canvas, Size size) {
    const step = 9.0;
    final dot = Paint()..color = FbdColors.ink.withValues(alpha: 0.10);
    final reach = size.height * 0.3;
    for (var row = 0; row * step < reach; row++) {
      final radius = 2.6 * (1 - row * step / reach);
      for (var x = row.isEven ? 0.0 : step / 2; x < size.width; x += step) {
        canvas
          ..drawCircle(Offset(x, row * step), radius, dot)
          ..drawCircle(Offset(x, size.height - row * step), radius, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_PitchPainter oldDelegate) => false;
}
