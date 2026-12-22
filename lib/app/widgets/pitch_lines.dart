import 'dart:math';

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// The markings of the 40 × 60 m match pitch, drawn in [field]. Across the
/// field everything is measured in widths and along it in lengths, so a field
/// of another shape keeps every line in its place: the table pitch that fills
/// the phone shrinks onto the match pitch line on line. Circles go by the
/// width.
void paintPitchLines(Canvas canvas, Rect field, Color color) {
  final r = field, mx = r.center.dx, my = r.center.dy;
  double across(double m) => m * r.width / 40;
  double along(double m) => m * r.height / 60;
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  final spot = Paint()..color = color;
  canvas
    ..drawRect(r, line..strokeWidth = 2)
    ..drawLine(Offset(r.left, my), Offset(r.right, my), line..strokeWidth = 1.6)
    ..drawCircle(Offset(mx, my), across(5.5), line)
    ..drawCircle(Offset(mx, my), 3.2, spot);
  for (final s in [1.0, -1.0]) {
    final y = s > 0 ? r.top : r.bottom;
    canvas
      ..drawRect(
        Rect.fromLTRB(mx - across(9.5), y, mx + across(9.5), y + s * along(10)),
        line,
      )
      ..drawRect(
        Rect.fromLTRB(mx - across(5), y, mx + across(5), y + s * along(4)),
        line,
      )
      ..drawCircle(Offset(mx, y + s * along(7.5)), 2.6, spot);
    // The part of the arc outside the penalty area.
    final reach = along(2.5) / across(4.5);
    if (reach < 1) {
      final a = acos(reach);
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(mx, y + s * along(7.5)),
          radius: across(4.5),
        ),
        s * pi / 2 - a,
        2 * a,
        false,
        line,
      );
    }
  }
  for (final (i, c) in [
    r.topLeft,
    r.topRight,
    r.bottomRight,
    r.bottomLeft,
  ].indexed) {
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: 9),
      i * pi / 2,
      pi / 2,
      false,
      line,
    );
  }
}

/// The dots printed over both pitches, the paper one and the grass: small
/// and even, two in every 10 × 10 square.
void paintPitchDots(Canvas canvas, Rect area, Color color) {
  final image = _dots[color] ??= _dotImage(color);
  canvas.drawRect(
    area,
    Paint()
      ..shader = ImageShader(
        image,
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.diagonal3Values(1 / 3, 1 / 3, 1).storage,
      ),
  );
}

final _dots = <Color, ui.Image>{};

ui.Image _dotImage(Color color) {
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  final paint = Paint()..color = color;
  c.drawCircle(const Offset(7.5, 7.5), 2.7, paint);
  c.drawCircle(const Offset(22.5, 22.5), 2.7, paint);
  return recorder.endRecording().toImageSync(30, 30);
}
