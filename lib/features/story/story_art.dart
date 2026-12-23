import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';

/// Printed dots that shrink from the bottom of [area] to its top.
void paintHalftone(Canvas canvas, Rect area, Color color, {double step = 11}) {
  final paint = Paint()..color = color;
  var row = 0;
  for (var y = area.top; y < area.bottom + step; y += step * .87, row++) {
    final r = step * .42 * ((y - area.top) / area.height).clamp(0.0, 1.0);
    for (
      var x = area.left + (row.isOdd ? step / 2 : 0);
      x < area.right + step;
      x += step
    ) {
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }
}

void paintRays(Canvas canvas, Size size, Offset center, Color color, int rays) {
  final paint = Paint()..color = color;
  final reach = size.longestSide * 1.5;
  for (var i = 0; i < rays; i++) {
    final a = i * 2 * pi / rays, half = pi / rays / 2;
    canvas.drawPath(
      Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + cos(a - half) * reach,
          center.dy + sin(a - half) * reach,
        )
        ..lineTo(
          center.dx + cos(a + half) * reach,
          center.dy + sin(a + half) * reach,
        )
        ..close(),
      paint,
    );
  }
}

Path _poly(List<Offset> points) => Path()..addPolygon(points, true);

void _line(Canvas canvas, List<Offset> points, double width, Color color) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (final p in points.skip(1)) {
    path.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
}

void paintBall(Canvas canvas, Offset c, double r) {
  canvas
    ..drawCircle(c, r, Paint()..color = FbdColors.raised)
    ..save()
    ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
  Path pentagon(Offset at, double size, double turn) => _poly([
    for (var i = 0; i < 5; i++)
      at + Offset.fromDirection(turn + i * 2 * pi / 5, size),
  ]);
  final ink = Paint()..color = FbdColors.ink;
  canvas.drawPath(pentagon(c, r * .36, -pi / 2), ink);
  for (var i = 0; i < 5; i++) {
    final a = -pi / 2 + i * 2 * pi / 5;
    canvas.drawPath(
      pentagon(c + Offset.fromDirection(a, r * 1.02), r * .36, a + pi),
      ink,
    );
    _line(
      canvas,
      [
        c + Offset.fromDirection(a, r * .3),
        c + Offset.fromDirection(a, r * .8),
      ],
      r * .07,
      FbdColors.ink,
    );
  }
  canvas
    ..restore()
    ..drawCircle(
      c,
      r,
      Paint()
        ..color = FbdColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(2, r * .1),
    );
}

/// A wet night on a small pitch between blocks of flats: the keeper flies.
class NightPitch extends CustomPainter {
  NightPitch(this.time) : super(repaint: time);

  /// 0 to 1, over and over.
  final Animation<double> time;

  static const _sky = FbdColors.ink, _far = Color(0xFF1F3B50);
  static const _grass = Color(0xFF1F4D3A), _grassLight = Color(0xFF2A5F48);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset at(double x, double y) => Offset(x * w, y * h);
    canvas.drawRect(Offset.zero & size, Paint()..color = _sky);
    // Flats with a few lit windows.
    for (final (i, (x, width, top)) in const [
      (.0, .17, .3),
      (.15, .13, .2),
      (.3, .2, .36),
      (.52, .14, .16),
      (.68, .17, .32),
      (.86, .16, .22),
    ].indexed) {
      canvas.drawRect(
        Rect.fromLTRB(x * w, top * h, (x + width) * w, .72 * h),
        Paint()..color = _far,
      );
      for (var row = 0; row < 5; row++) {
        for (var col = 0; col < 3; col++) {
          if ((i * 7 + row * 3 + col * 5) % 4 != 0) continue;
          canvas.drawRect(
            Rect.fromLTWH(
              (x + width * (.17 + col * .27)) * w,
              (top + .04 + row * .075) * h,
              w * .018,
              h * .034,
            ),
            Paint()..color = FbdColors.tierGold,
          );
        }
      }
    }
    // The light of two lamps.
    final light = Paint()..color = FbdColors.paper.withValues(alpha: .13);
    canvas
      ..drawPath(_poly([at(.05, .02), at(.62, .8), at(-.1, .8)]), light)
      ..drawPath(_poly([at(.95, .02), at(1.1, .8), at(.3, .8)]), light);
    for (final x in const [.05, .95]) {
      _line(canvas, [at(x, .03), at(x, .72)], 4, FbdColors.ink);
      canvas.drawRect(
        Rect.fromCenter(center: at(x, .045), width: w * .1, height: h * .05),
        Paint()..color = FbdColors.raised,
      );
    }
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(
        Rect.fromLTRB(0, (.72 + i * .05) * h, w, (.77 + i * .05) * h + 1),
        Paint()..color = i.isEven ? _grass : _grassLight,
      );
    }
    // The goal.
    final net = Paint()
      ..color = FbdColors.paper.withValues(alpha: .4)
      ..strokeWidth = 1;
    for (var i = 1; i < 14; i++) {
      final x = .2 + i * .6 / 14;
      canvas.drawLine(at(x, .3), at(x, .78), net);
    }
    for (var i = 1; i < 7; i++) {
      final y = .3 + i * .48 / 7;
      canvas.drawLine(at(.2, y), at(.8, y), net);
    }
    _line(
      canvas,
      [at(.2, .79), at(.2, .3), at(.8, .3), at(.8, .79)],
      7,
      FbdColors.raised,
    );
    // The keeper, a cut-out with a light edge; he hangs in the air.
    final sway = sin(time.value * 2 * pi) * h * .008;
    Offset body(double x, double y) => Offset(x * w, y * h + sway);
    final unit = w * .05;
    for (final (grow, shirt, limb) in [
      (7.0, FbdColors.raised, FbdColors.raised),
      (0.0, FbdColors.accent, FbdColors.ink),
    ]) {
      _line(
        canvas,
        [body(.57, .56), body(.68, .55), body(.76, .63)],
        unit * .85 + grow,
        limb,
      );
      _line(
        canvas,
        [body(.57, .56), body(.66, .64), body(.72, .74)],
        unit * .85 + grow,
        limb,
      );
      _line(
        canvas,
        [body(.45, .49), body(.56, .56)],
        unit * 1.75 + grow,
        shirt,
      );
      _line(
        canvas,
        [body(.43, .47), body(.35, .43), body(.285, .385)],
        unit * .7 + grow,
        shirt,
      );
      _line(
        canvas,
        [body(.45, .51), body(.36, .5), body(.29, .44)],
        unit * .7 + grow,
        shirt,
      );
      canvas.drawCircle(
        body(.395, .405),
        unit * .72 + grow / 2,
        Paint()..color = grow > 0 ? FbdColors.raised : FbdColors.sunken,
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: body(.395, .405), radius: unit * .72),
      pi * .95,
      pi * 1.05,
      true,
      Paint()..color = FbdColors.ink,
    );
    for (final glove in [body(.275, .375), body(.28, .435)]) {
      canvas.drawCircle(glove, unit * .5, Paint()..color = FbdColors.tierGold);
    }
    // The ball is still on its way.
    final ball = at(.1, .3);
    for (final (dx, dy, length) in const [
      (-.4, .6, 2.6),
      (.1, 1.0, 3.4),
      (.7, .9, 2.2),
    ]) {
      final from = ball + Offset(dx, dy) * unit;
      _line(
        canvas,
        [from, from + Offset(-.45, 1) * unit * length],
        4,
        FbdColors.coinLight,
      );
    }
    paintBall(canvas, ball, unit * .8);
    _rain(canvas, size, time.value);
  }

  @override
  bool shouldRepaint(NightPitch oldDelegate) => false;
}

void _rain(Canvas canvas, Size size, double time) {
  final rain = Paint()
    ..color = FbdColors.paper.withValues(alpha: .5)
    ..strokeWidth = 1.6;
  final random = Random(4);
  for (var i = 0; i < 90; i++) {
    final x = random.nextDouble() * 1.2, speed = 2 + random.nextInt(3);
    final y = (random.nextDouble() + time * speed) % 1.0 * 1.15 - .1;
    final from = Offset((x - y * .1) * size.width, y * size.height);
    canvas.drawLine(
      from,
      from + Offset(-size.height * .009, size.height * .075),
      rain,
    );
  }
}

/// A boot meets the ball, close to the wet grass.
class Shot extends CustomPainter {
  Shot(this.time) : super(repaint: time);

  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset at(double x, double y) => Offset(w / 2 + (x - .5) * h * 1.1, y * h);
    canvas.drawRect(Offset.zero & size, Paint()..color = FbdColors.ink);
    paintRays(canvas, size, at(.57, .63), const Color(0xFF1F3B50), 18);
    for (var i = 0; i < 3; i++) {
      canvas.drawRect(
        Rect.fromLTRB(0, (.82 + i * .07) * h, w, (.89 + i * .07) * h + 1),
        Paint()
          ..color = i.isEven
              ? const Color(0xFF1F4D3A)
              : const Color(0xFF2A5F48),
      );
    }
    // The bang between boot and ball.
    final hit = at(.6, .64);
    canvas.drawPath(
      _poly([
        for (var i = 0; i < 22; i++)
          hit +
              Offset.fromDirection(
                i * pi / 11 + .1,
                h * (i.isEven ? .33 + (i % 4) * .03 : .2),
              ),
      ]),
      Paint()..color = FbdColors.coinLight,
    );
    // The leg: skin, sock with two bands, boot.
    for (final grow in const [10.0, 0.0]) {
      Color c(Color color) => grow > 0 ? FbdColors.raised : color;
      _line(
        canvas,
        [at(-.12, -.12), at(.2, .24)],
        h * .25 + grow,
        c(FbdColors.accent),
      );
      _line(
        canvas,
        [at(.2, .24), at(.28, .4)],
        h * .16 + grow,
        c(FbdColors.sunken),
      );
      _line(
        canvas,
        [at(.28, .4), at(.37, .64)],
        h * .17 + grow,
        c(FbdColors.textSecondary),
      );
      final boot = _poly([
        at(.28, .63),
        at(.45, .56),
        at(.5, .63),
        at(.62, .7),
        at(.61, .77),
        at(.3, .76),
      ]);
      canvas
        ..drawPath(boot, Paint()..color = c(FbdColors.accent))
        ..drawPath(
          boot,
          Paint()
            ..color = c(FbdColors.accent)
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = h * .03 + grow,
        );
    }
    _line(canvas, [at(.27, .48), at(.38, .44)], h * .03, FbdColors.paper);
    _line(canvas, [at(.29, .53), at(.4, .49)], h * .03, FbdColors.paper);
    for (final x in const [.34, .42, .5]) {
      _line(canvas, [at(x, .8), at(x, .82)], h * .035, FbdColors.raised);
    }
    for (final (x, y) in const [(.45, .61), (.5, .65)]) {
      _line(
        canvas,
        [at(x - .02, y + .03), at(x + .02, y - .015)],
        h * .014,
        FbdColors.paper,
      );
    }
    paintBall(canvas, at(.76, .56), h * .15);
    // Water that jumps off the grass.
    final random = Random(7);
    for (var i = 0; i < 16; i++) {
      final a = -pi * (.05 + random.nextDouble() * .9);
      final from = at(.58, .82) + Offset.fromDirection(a, h * .14);
      _line(
        canvas,
        [from, from + Offset.fromDirection(a, h * (.03 + i % 4 * .02))],
        3,
        FbdColors.paper,
      );
    }
    _rain(canvas, size, time.value);
  }

  @override
  bool shouldRepaint(Shot oldDelegate) => false;
}

void _hand(Canvas canvas, Offset at, double u, double side, Color sleeve) {
  Offset p(double x, double y) => at + Offset(side * x, y) * u;
  for (final (grow, isEdge) in [(u * .16, true), (0.0, false)]) {
    Color c(Color color) => isEdge ? FbdColors.ink : color;
    _line(canvas, [p(.9, 1.5), p(2.6, 4)], u * 1.7 + grow, c(sleeve));
    _line(
      canvas,
      [p(.35, .5), p(.8, 1.2)],
      u * 1.15 + grow,
      c(FbdColors.sunken),
    );
    _line(
      canvas,
      [p(.2, .35), p(-.75, -.35)],
      u * .5 + grow,
      c(FbdColors.sunken),
    );
  }
  _line(canvas, [p(-.62, -.33), p(-.86, -.5)], u * .24, FbdColors.paper);
}

/// Two hands round the edges of a page, seen by the one who reads it.
class ReadingHands extends CustomPainter {
  const ReadingHands();

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width * .085;
    for (final side in const [-1.0, 1.0]) {
      _hand(
        canvas,
        Offset(size.width * (.5 + side * .415), size.height * .8),
        u,
        side,
        FbdColors.textSecondary,
      );
    }
  }

  @override
  bool shouldRepaint(ReadingHands oldDelegate) => false;
}

/// An open newspaper from its outer side, held by the one behind it.
class HeldPaper extends CustomPainter {
  const HeldPaper();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset at(double x, double y) => Offset(x * w, y * h);
    final fill = Paint()..color = FbdColors.raised;
    final edge = Paint()
      ..color = FbdColors.ink
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 5;
    for (final side in const [-1.0, 1.0]) {
      Offset s(double x, double y) => at(.5 + side * x, y);
      final page = _poly([s(0, .1), s(.46, 0), s(.46, .94), s(0, 1.04)]);
      canvas
        ..drawPath(page, fill)
        ..drawPath(page, edge)
        ..drawPath(
          _poly([s(.06, .19), s(.4, .115), s(.4, .22), s(.06, .295)]),
          Paint()..color = side < 0 ? FbdColors.ink : FbdColors.accent,
        )
        ..drawPath(
          _poly([s(.06, .36), s(.4, .285), s(.4, .55), s(.06, .625)]),
          Paint()
            ..color = side < 0 ? FbdColors.tierGold : FbdColors.disabledFill,
        );
      for (var i = 0; i < 3; i++) {
        final y = .7 + i * .08;
        _line(canvas, [s(.07, y), s(.39, y - .07)], 4, FbdColors.disabledFill);
      }
      for (var i = 0; i < 4; i++) {
        final y = .4 + i * .085;
        for (final (width, color) in [
          (h * .1, FbdColors.ink),
          (h * .07, FbdColors.sunken),
        ]) {
          _line(canvas, [s(.49, y), s(.41, y + .015)], width, color);
        }
      }
    }
  }

  @override
  bool shouldRepaint(HeldPaper oldDelegate) => false;
}

/// Darkens everything but the thing to touch and beats round it.
class Spotlight extends CustomPainter {
  Spotlight({
    required this.hole,
    required this.ring,
    required this.shown,
    required this.beat,
  }) : super(repaint: Listenable.merge([shown, beat]));

  /// What stays bright, and what is to be touched.
  final GlobalKey hole, ring;
  final Animation<double> shown, beat;

  static Path? _place(GlobalKey key, double grow) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final rect = (Offset.zero & box.size).inflate(grow);
    final toScreen = box.getTransformTo(null);
    return _poly([
      for (final corner in [
        rect.topLeft,
        rect.topRight,
        rect.bottomRight,
        rect.bottomLeft,
      ])
        MatrixUtils.transformPoint(toScreen, corner),
    ]);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (shown.value == 0) return;
    final bright = _place(hole, 5), touch = _place(ring, 5 + beat.value * 9);
    if (bright == null || touch == null) return;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        bright,
      ),
      Paint()..color = FbdColors.ink.withValues(alpha: .62 * shown.value),
    );
    for (final (width, color) in [
      (11.0, FbdColors.ink),
      (5.0, FbdColors.coinLight),
    ]) {
      canvas.drawPath(
        touch,
        Paint()
          ..color = color.withValues(alpha: shown.value)
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width,
      );
    }
  }

  @override
  bool shouldRepaint(Spotlight oldDelegate) =>
      oldDelegate.hole != hole || oldDelegate.ring != ring;
}

/// The backs of the photographers; their flashes go off by turns.
class Photographers extends CustomPainter {
  Photographers(this.time) : super(repaint: time);

  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    for (final (i, (x, y)) in const [
      (.1, .8),
      (.34, .88),
      (.66, .88),
      (.9, .79),
    ].indexed) {
      final c = Offset(x * w, y * h);
      final u = h * .095;
      final flash = (time.value * 5 + i * .27) % 1;
      for (final (grow, color) in [
        (6.0, FbdColors.paper),
        (0.0, FbdColors.ink),
      ]) {
        final paint = Paint()..color = color;
        canvas
          ..drawCircle(c, u * .75 + grow / 2, paint)
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                c.dx - u * 1.6,
                c.dy + u * .8,
                c.dx + u * 1.6,
                h + 20,
              ).inflate(grow / 2),
              Radius.circular(u),
            ),
            paint,
          )
          ..drawRect(
            Rect.fromCenter(
              center: c + Offset(u * .9, -u * .75),
              width: u * 1.4,
              height: u * .9,
            ).inflate(grow / 2),
            paint,
          );
      }
      if (flash < .3) {
        final at = c + Offset(u * .9, -u * 1.5);
        final r = u * 2.3 * (1 - flash / .3);
        canvas.drawPath(
          _poly([
            for (var k = 0; k < 16; k++)
              at + Offset.fromDirection(k * pi / 8, k.isEven ? r : r * .35),
          ]),
          Paint()..color = FbdColors.raised,
        );
      }
    }
  }

  @override
  bool shouldRepaint(Photographers oldDelegate) => false;
}

/// Two clubs, a cut across the middle.
class Rivals extends CustomPainter {
  const Rivals(this.mine, this.rival);

  final Kit mine, rival;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void half(List<Offset> corners, Kit kit) {
      canvas
        ..save()
        ..clipPath(_poly(corners))
        ..drawPaint(Paint()..color = kit.primary);
      paintRays(
        canvas,
        size,
        size.center(Offset.zero),
        Color.lerp(kit.primary, FbdColors.ink, .3)!,
        20,
      );
      canvas.restore();
    }

    half([
      Offset.zero,
      Offset(w * .64, 0),
      Offset(w * .36, h),
      Offset(0, h),
    ], mine);
    half([
      Offset(w * .64, 0),
      Offset(w, 0),
      Offset(w, h),
      Offset(w * .36, h),
    ], rival);
    canvas.drawLine(
      Offset(w * .65, -h * .03),
      Offset(w * .35, h * 1.03),
      Paint()
        ..color = FbdColors.ink
        ..strokeWidth = 14,
    );
    canvas.drawLine(
      Offset(w * .65, -h * .03),
      Offset(w * .35, h * 1.03),
      Paint()
        ..color = FbdColors.paper
        ..strokeWidth = 5,
    );
  }

  @override
  bool shouldRepaint(Rivals oldDelegate) =>
      oldDelegate.mine != mine || oldDelegate.rival != rival;
}

/// Two gloves round the ball.
class GlovesOnBall extends CustomPainter {
  const GlovesOnBall();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * .5, size.height * .56);
    final r = size.height * .29;
    canvas.drawRect(Offset.zero & size, Paint()..color = FbdColors.accent);
    paintRays(canvas, size, c, const Color(0xFF93231C), 18);
    paintBall(canvas, c, r);
    for (final side in const [-1.0, 1.0]) {
      Offset at(double x, double y) => c + Offset(side * x * r, y * r);
      final arm = _poly([
        at(1.05, .25),
        at(1.75, -.15),
        at(4, 1.5),
        at(4, 3),
        at(1.4, 1.1),
      ]);
      canvas
        ..drawPath(arm, Paint()..color = FbdColors.ink)
        ..drawPath(
          _poly([at(1.75, 1.4), at(2.3, .25), at(2.6, .5), at(2.05, 1.7)]),
          Paint()..color = FbdColors.paper,
        );
      final fingers = [
        [at(1.3, -.05), at(.85, -.62), at(.38, -.6)],
        [at(1.3, .15), at(.78, -.24), at(.24, -.18)],
        [at(1.3, .4), at(.8, .16), at(.3, .24)],
        [at(1.35, .62), at(.9, .56), at(.48, .62)],
      ];
      for (final (grow, color) in [
        (r * .14, FbdColors.ink),
        (0.0, FbdColors.tierGold),
      ]) {
        canvas.drawPath(
          _poly([at(1, -.25), at(1.6, -.3), at(1.95, .5), at(1.2, 1)]),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = r * .22 + grow,
        );
        for (final finger in fingers) {
          _line(canvas, finger, r * .27 + grow, color);
        }
      }
      canvas.drawPath(
        _poly([at(1, -.25), at(1.6, -.3), at(1.95, .5), at(1.2, 1)]),
        Paint()..color = FbdColors.tierGold,
      );
      for (final (a, b) in [
        (at(1.2, -.1), at(.72, -.43)),
        (at(1.2, .22), at(.7, -.02)),
        (at(1.25, .5), at(.78, .38)),
      ]) {
        _line(canvas, [a, b], r * .06, FbdColors.ink);
      }
    }
  }

  @override
  bool shouldRepaint(GlovesOnBall oldDelegate) => false;
}

/// A phone that will not stop ringing.
class RingingPhone extends CustomPainter {
  RingingPhone(this.time) : super(repaint: time);

  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * .36, size.height * .56);
    final u = size.height * .3;
    canvas.drawRect(Offset.zero & size, Paint()..color = FbdColors.ink);
    paintRays(canvas, size, c, const Color(0xFF1F3B50), 16);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(-.2 + sin(time.value * 40 * pi) * .05);
    RRect box(double x, double y, double r) => RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: u * x, height: u * y),
      Radius.circular(u * r),
    );
    canvas
      ..drawRRect(box(1.4, 2.5, .24), Paint()..color = FbdColors.paper)
      ..drawRRect(box(1.28, 2.38, .2), Paint()..color = FbdColors.ink)
      ..drawRRect(box(1.12, 2.1, .08), Paint()..color = FbdColors.accent)
      ..drawCircle(
        Offset(-u * .26, u * .7),
        u * .17,
        Paint()..color = FbdColors.paper,
      )
      ..drawCircle(
        Offset(u * .26, u * .7),
        u * .17,
        Paint()..color = FbdColors.tierGold,
      )
      ..drawPath(
        // A crest nobody can make out yet.
        Path()
          ..moveTo(-u * .32, -u * .75)
          ..lineTo(u * .32, -u * .75)
          ..lineTo(u * .32, -u * .3)
          ..quadraticBezierTo(u * .3, 0, 0, u * .16)
          ..quadraticBezierTo(-u * .3, 0, -u * .32, -u * .3)
          ..close(),
        Paint()..color = FbdColors.paper,
      );
    final mark = TextPainter(
      text: TextSpan(
        text: '?',
        style: FbdText.titleL.copyWith(fontSize: u * .62, color: FbdColors.ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    mark.paint(canvas, Offset(-mark.width / 2, -u * .36 - mark.height / 2));
    canvas.restore();
    for (final side in const [-1.0, 1.0]) {
      for (var i = 0; i < 2; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: u * (1.35 + i * .3)),
          side > 0 ? -.5 : pi - .5,
          1,
          false,
          Paint()
            ..color = FbdColors.tierGold
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 6,
        );
      }
    }
  }

  @override
  bool shouldRepaint(RingingPhone oldDelegate) => false;
}

/// The way out to the pitch, with the keeper seen from behind.
class Tunnel extends CustomPainter {
  Tunnel(this.time, {required this.kit}) : super(repaint: time);

  final Animation<double> time;
  final Kit kit;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset at(double x, double y) => Offset(x * w, y * h);
    canvas.drawRect(Offset.zero & size, Paint()..color = FbdColors.ink);
    const wall = Color(0xFF1F3B50), wallFar = Color(0xFF2B4C64);
    canvas
      ..drawPath(
        _poly([at(0, 0), at(.24, .2), at(.24, .62), at(0, 1)]),
        Paint()..color = wall,
      )
      ..drawPath(
        _poly([at(1, 0), at(.76, .2), at(.76, .62), at(1, 1)]),
        Paint()..color = wall,
      );
    for (final x in const [.08, .16]) {
      final top = x / .24 * .2, bottom = 1 - x / .24 * .38;
      _line(canvas, [at(x, top), at(x, bottom)], 3, wallFar);
      _line(canvas, [at(1 - x, top), at(1 - x, bottom)], 3, wallFar);
    }
    final mouth = Rect.fromLTRB(.24 * w, .2 * h, .76 * w, .62 * h);
    canvas
      ..save()
      ..clipRect(mouth)
      ..drawRect(mouth, Paint()..color = FbdColors.raised);
    paintRays(
      canvas,
      size,
      at(.5, .5),
      FbdColors.coinLight.withValues(alpha: .8),
      16,
    );
    // The stand, dotted with people, then the grass.
    canvas.drawRect(
      Rect.fromLTRB(0, .37 * h, w, .53 * h),
      Paint()..color = FbdColors.accent,
    );
    final random = Random(2);
    for (var i = 0; i < 150; i++) {
      final jump = sin((time.value * 4 + random.nextDouble()) * 2 * pi) * 2;
      canvas.drawCircle(
        at(.24 + random.nextDouble() * .52, .38 + random.nextDouble() * .14) +
            Offset(0, jump),
        3.4,
        Paint()
          ..color = [FbdColors.paper, FbdColors.ink, FbdColors.tierGold][i % 3],
      );
    }
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(
        Rect.fromLTRB(0, (.53 + i * .025) * h, w, (.555 + i * .025) * h + 1),
        Paint()
          ..color = i.isEven
              ? const Color(0xFF2A5F48)
              : const Color(0xFF1F4D3A),
      );
    }
    canvas
      ..restore()
      ..drawPath(
        _poly([at(.24, .62), at(.76, .62), at(.98, 1), at(.02, 1)]),
        Paint()..color = FbdColors.paper.withValues(alpha: .2),
      );
    // The keeper.
    final bob = sin(time.value * 4 * pi) * h * .004;
    Offset me(double x, double y) => Offset(x * w, y * h + bob);
    final primary = kit.primary, secondary = kit.secondary;
    for (final (grow, shirt, limb, skin) in [
      (10.0, FbdColors.raised, FbdColors.raised, FbdColors.raised),
      (0.0, primary, FbdColors.ink, FbdColors.sunken),
    ]) {
      for (final side in const [-1, 1]) {
        _line(
          canvas,
          [
            me(.5 + side * .055, .7),
            me(.5 + side * .085, .81),
            me(.5 + side * .095, .93),
          ],
          w * .085 + grow,
          limb,
        );
        _line(
          canvas,
          [
            me(.5 + side * .13, .49),
            me(.5 + side * .225, .57),
            me(.5 + side * .2, .655),
          ],
          w * .07 + grow,
          shirt,
        );
        canvas.drawCircle(
          me(.5 + side * .197, .675),
          w * .046 + grow / 2,
          Paint()..color = grow > 0 ? FbdColors.raised : FbdColors.tierGold,
        );
      }
      final torso = _poly([me(.36, .47), me(.64, .47), me(.6, .7), me(.4, .7)]);
      canvas
        ..drawPath(torso, Paint()..color = shirt)
        ..drawPath(
          torso,
          Paint()
            ..color = shirt
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = w * .03 + grow,
        );
      _line(canvas, [me(.5, .42), me(.5, .45)], w * .07 + grow, skin);
      canvas.drawOval(
        Rect.fromCenter(
          center: me(.5, .385),
          width: w * .15 + grow,
          height: h * .078 + grow,
        ),
        Paint()..color = grow > 0 ? FbdColors.raised : FbdColors.ink,
      );
    }
    final number = TextPainter(
      text: TextSpan(
        text: '1',
        style: outlined(
          FbdText.titleL.copyWith(fontSize: w * .22, color: secondary),
          width: 6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(
      canvas,
      me(.5, .585) - Offset(number.width / 2, number.height / 2),
    );
  }

  @override
  bool shouldRepaint(Tunnel oldDelegate) => oldDelegate.kit != kit;
}

/// A signature that grows with [progress].
class Signature extends CustomPainter {
  const Signature(this.progress, this.name);

  final double progress;
  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0) return;
    final random = Random(name.hashCode);
    final path = Path()..moveTo(size.width * .06, size.height * .7);
    final letters = name.length.clamp(4, 12);
    final step = size.width * .8 / letters;
    var x = size.width * .06;
    for (var i = 0; i < letters; i++) {
      final up = size.height * (i == 0 ? .05 : .2 + random.nextDouble() * .3);
      path.cubicTo(
        x + step * .9,
        up,
        x - step * .3,
        up,
        x + step * .45,
        size.height * (.65 + random.nextDouble() * .15),
      );
      path.quadraticBezierTo(
        x + step * .7,
        size.height * .85,
        x += step,
        size.height * .6,
      );
    }
    path.quadraticBezierTo(
      size.width,
      size.height * .4,
      size.width * .2,
      size.height * .95,
    );
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = FbdColors.glowMine
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.4,
    );
  }

  @override
  bool shouldRepaint(Signature oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.name != name;
}

/// Somebody of the story: a drawn face with a suit, perhaps with a hat.
class StoryPerson extends StatelessWidget {
  const StoryPerson(
    this.face, {
    super.key,
    required this.width,
    this.kit = const Kit(FbdColors.ink, FbdColors.paper),
    this.hasHat = false,
    this.isMirrored = false,
  });

  /// The name of a portrait.
  final String face;
  final double width;
  final Kit kit;
  final bool hasHat;
  final bool isMirrored;

  @override
  Widget build(BuildContext context) => Transform.flip(
    flipX: isMirrored,
    child: SizedBox(
      width: width,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          StoryFace(face, width: width, kit: kit),
          if (hasHat)
            Positioned.fill(child: CustomPaint(painter: _Hat(width / 200))),
        ],
      ),
    ),
  );
}

class _Hat extends CustomPainter {
  const _Hat(this.scale);

  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(double x, double y) => Offset(x, y) * scale;
    final crown = _poly([
      at(52, 26),
      at(58, -22),
      at(80, -32),
      at(97, -25),
      at(118, -30),
      at(134, -14),
      at(138, 26),
    ]);
    final brim = _poly([
      at(24, 32),
      at(50, 20),
      at(140, 20),
      at(172, 34),
      at(140, 40),
      at(52, 40),
    ]);
    final fill = Paint()..color = FbdColors.textSecondary;
    final line = Paint()
      ..color = FbdColors.ink
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 5 * scale;
    canvas
      ..drawPath(crown, fill)
      ..drawPath(
        _poly([at(53, 8), at(137, 8), at(139, 24), at(51, 24)]),
        Paint()..color = FbdColors.accent,
      )
      ..drawPath(crown, line)
      ..drawPath(brim, fill)
      ..drawPath(brim, line);
  }

  @override
  bool shouldRepaint(_Hat oldDelegate) => false;
}

/// A drawn face by its file name, in the shirt of [kit].
class StoryFace extends StatelessWidget {
  const StoryFace(
    this.name, {
    super.key,
    required this.width,
    this.kit = Kit.unsigned,
  });

  /// The faces a keeper can have.
  static const all = ['keeper', 'p001', 'p002', 'p003', 'p004', 'p006'];

  /// The one who finds him.
  static const scout = 'p005';

  final String name;
  final double width;
  final Kit kit;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/portraits/$name.svg',
    width: width,
    fit: BoxFit.fitWidth,
    colorMapper: KitMapper(kit.primary, kit.secondary),
    excludeFromSemantics: true,
  );
}

/// Dots or rays behind a face.
class PanelBack extends CustomPainter {
  const PanelBack(this.color, this.print, {this.hasRays = false});

  final Color color, print;
  final bool hasRays;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    hasRays
        ? paintRays(
            canvas,
            size,
            Offset(size.width / 2, size.height * .6),
            print,
            16,
          )
        : paintHalftone(canvas, Offset.zero & size, print);
  }

  @override
  bool shouldRepaint(PanelBack oldDelegate) =>
      oldDelegate.color != color || oldDelegate.print != print;
}
