import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// The paper of the cards: a fine weave, unlike the dots of the things to
/// press.
class CardPaper extends CustomPainter {
  const CardPaper(this.color, {this.hasFrame = false});

  final Color color;

  /// A thin printed line inside the edge.
  final bool hasFrame;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = color.computeLuminance() < .06;
    final thread = Paint()
      ..strokeWidth = 1
      ..color = isDark
          ? FbdColors.raised.withValues(alpha: .055)
          : FbdColors.ink.withValues(alpha: .05);
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    for (var y = 1.5; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thread);
    }
    for (var x = 1.5; x < size.width; x += 3) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), thread);
    }
    if (!hasFrame) return;
    canvas.drawRect(
      (Offset.zero & size).deflate(4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = (isDark ? FbdColors.raised : FbdColors.ink).withValues(
          alpha: .28,
        ),
    );
  }

  @override
  bool shouldRepaint(CardPaper old) =>
      old.color != color || old.hasFrame != hasFrame;
}

/// The metal behind a player: engraved rays and a light across them.
class CardFoil extends CustomPainter {
  const CardFoil(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final center = Offset(size.width * .5, size.height * .62);
    final reach = size.longestSide * 1.3;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(area, Paint()..color = color);
    final ray = Paint()..color = FbdColors.raised.withValues(alpha: .2);
    const rays = 26;
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * pi / rays, half = pi / rays / 2.4;
      canvas.drawPath(
        Path()..addPolygon([
          center,
          center + Offset(cos(a - half), sin(a - half)) * reach,
          center + Offset(cos(a + half), sin(a + half)) * reach,
        ], true),
        ray,
      );
    }
    final ring = Paint()
      ..color = FbdColors.ink.withValues(alpha: .1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var r = 8.0; r < reach; r += 7) {
      canvas.drawCircle(center, r, ring);
    }
    final light = Paint()..color = FbdColors.raised.withValues(alpha: .24);
    final slant = size.height * .5;
    for (final (at, width) in [(.52, .2), (.8, .05)]) {
      final x = size.width * at;
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x + slant, 0),
          Offset(x + slant + size.width * width, 0),
          Offset(x + size.width * width - slant * .2, size.height),
          Offset(x - slant * .2, size.height),
        ], true),
        light,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CardFoil old) => old.color != color;
}
