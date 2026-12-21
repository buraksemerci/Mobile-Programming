import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/pitch_theme.dart';
import '../../app/theme.dart';
import '../../app/widgets/pitch_lines.dart';
import '../../core/sim/engine/match_engine.dart';

/// Everything the pitch shows at one moment.
class PitchScene {
  const PitchScene({
    required this.frame,
    required this.next,
    required this.between,
    required this.mySide,
    required this.theme,
    this.rivalTheme,
    this.rivalTo = 0,
    this.mineFrom = 0,
    this.drawn = 1,
    this.trail = const [],
    this.netWave = 0,
    this.netTop = false,
    this.netX = 0,
    this.ballTurn = 0,
    this.fade = 0,
    this.rivalAway = 0,
    this.showPlayers = true,
    this.showBall = true,
  });

  final Frame frame;
  final Frame next;

  /// 0 to 1 from [frame] to [next].
  final double between;

  /// 0 for home: home plays upwards on the home phone, away on the other.
  final int mySide;
  final PitchTheme theme;
  final PitchTheme? rivalTheme;

  /// Where the rival's grass ends and where mine begins, as shares of the
  /// pitch from its top: 0 and 0 when mine covers it all; in between lies the
  /// paper pitch.
  final double rivalTo;
  final double mineFrom;

  /// How much of the outline, the lines and the goals shows.
  final double drawn;

  /// False while the players are still walking on as cards.
  final bool showPlayers;

  /// Recent places of a shot, in pitch metres.
  final List<Offset> trail;

  /// How far the net bulges, in pixels, and where.
  final double netWave;
  final bool netTop;
  final double netX;
  final double ballTurn;

  /// How much the players fade while my goal runs over the screen.
  final double fade;

  /// 0 to 1 while the rival's players go off with their grass.
  final double rivalAway;

  /// False once the ball is off the pitch, at half time.
  final bool showBall;
}

/// Where the pitch lies on the screen; the goals stick out above and below.
class PitchGeometry {
  PitchGeometry(this.rect);

  static const goalDepth = 23.0;
  static const rim = 6.0;

  final Rect rect;

  double get _scale => rect.width / pitchWidth;

  /// Screen position of a point in pitch metres, seen by [mySide].
  Offset at(double x, double y, int mySide) {
    final (px, py) = mySide == 1 ? (pitchWidth - x, pitchLength - y) : (x, y);
    return Offset(rect.left + px * _scale, rect.bottom - py * _scale);
  }

  double get goalLeft => rect.center.dx - goalHalfWidth * _scale;
  double get goalRight => rect.center.dx + goalHalfWidth * _scale;
  double metres(double m) => m * _scale;
}

class PitchPainter extends CustomPainter {
  PitchPainter(this.scene, this.geometry);

  final PitchScene scene;
  final PitchGeometry geometry;

  static const _white = Color(0xFFFFFFFF);

  Rect get _r => geometry.rect;

  @override
  void paint(Canvas canvas, Size size) {
    if (scene.mineFrom < 1 || scene.rivalTo > 0 || scene.drawn > 0) {
      _pitch(canvas, size);
    }
    if (scene.showPlayers) _players(canvas);
  }

  void _pitch(Canvas canvas, Size size) {
    final edge = _edge(PitchGeometry.rim);
    canvas.save();
    canvas.clipPath(edge);
    _grass(canvas);
    canvas.restore();
    // The outline, the lines and the goals come once the grasses have met.
    final drawn = scene.drawn.clamp(0.0, 1.0);
    if (drawn == 0) return;
    if (drawn < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, drawn));
    }
    canvas.drawPath(
      edge,
      Paint()
        ..color = FbdColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _lines(canvas, _white.withValues(alpha: .62));
    _goal(canvas, top: true);
    _goal(canvas, top: false);
    if (drawn < 1) canvas.restore();
  }

  // ------------------------------------------------------------------ grass

  /// The pitch with a small rim, and the net-shaped grass behind each goal.
  Path _edge(double e) {
    final r = _r;
    final path = Path()..moveTo(r.left - e, r.top - e);
    _goalSide(path, top: true, e: e);
    path
      ..lineTo(r.right + e, r.top - e)
      ..lineTo(r.right + e, r.bottom + e);
    _goalSide(path, top: false, e: e);
    path
      ..lineTo(r.left - e, r.bottom + e)
      ..close();
    return path;
  }

  /// The outline of a net from above: it narrows to the back. Runs left to
  /// right at the top and right to left at the bottom.
  void _goalSide(Path path, {required bool top, required double e}) {
    final x0 = geometry.goalLeft - e, x1 = geometry.goalRight + e;
    final s = top ? -1.0 : 1.0, y = top ? _r.top : _r.bottom;
    final d = PitchGeometry.goalDepth + e;
    final (a, b, k) = top ? (x0, x1, 1.0) : (x1, x0, -1.0);
    final wave = scene.netWave != 0 && scene.netTop == top && e == 0;
    path
      ..lineTo(a, y + s * e)
      ..lineTo(a + 3 * k, y + s * (d - 6))
      ..quadraticBezierTo(a + 4 * k, y + s * d, a + 10 * k, y + s * d);
    if (wave) {
      final from = min(a, b) + 10, to = max(a, b) - 10;
      for (var i = 0; i <= 24; i++) {
        final x = top ? from + (to - from) * i / 24 : to - (to - from) * i / 24;
        final f =
            exp(-pow((x - scene.netX) / 11, 2)) *
            min(1.0, min((x - from) / 8, (to - x) / 8));
        path.lineTo(x, y + s * (d + scene.netWave * f));
      }
    } else {
      path.lineTo(b - 10 * k, y + s * d);
    }
    path
      ..quadraticBezierTo(b - 4 * k, y + s * d, b - 3 * k, y + s * (d - 6))
      ..lineTo(b, y + s * e);
  }

  void _grass(Canvas canvas) {
    final r = _r.inflate(PitchGeometry.rim + PitchGeometry.goalDepth);
    final mine = scene.theme, rival = scene.rivalTheme ?? mine.other;
    double y(double share) => r.top + r.height * share;
    if (scene.rivalTo > 0) {
      _stripes(
        canvas,
        rival,
        Rect.fromLTRB(r.left, r.top, r.right, y(scene.rivalTo)),
      );
    }
    if (scene.mineFrom < 1) {
      _stripes(
        canvas,
        mine,
        Rect.fromLTRB(r.left, y(scene.mineFrom), r.right, r.bottom),
      );
    }
    // A paper seam where the two grasses press on each other.
    if (scene.rivalTo > 0 && scene.rivalTo == scene.mineFrom) {
      canvas.drawRect(
        Rect.fromLTRB(
          r.left,
          y(scene.rivalTo) - 3,
          r.right,
          y(scene.rivalTo) + 3,
        ),
        Paint()..color = FbdColors.paper,
      );
    }
  }

  void _stripes(Canvas canvas, PitchTheme theme, Rect area) {
    canvas.save();
    canvas.clipRect(area);
    final h = _r.height / 10;
    for (var k = -1; k < 11; k++) {
      canvas.drawRect(
        Rect.fromLTWH(area.left, _r.top + k * h, area.width, h + .5),
        Paint()..color = (k + 2).isEven ? theme.dark : theme.light,
      );
    }
    paintPitchDots(canvas, area, const Color(0x33081410));
    canvas.restore();
  }

  // ------------------------------------------------------------------ lines

  void _lines(Canvas canvas, Color color) => paintPitchLines(canvas, _r, color);

  void _goal(Canvas canvas, {required bool top}) {
    final x0 = geometry.goalLeft, x1 = geometry.goalRight;
    final s = top ? -1.0 : 1.0, y = top ? _r.top : _r.bottom;
    final d = PitchGeometry.goalDepth;
    final net = Path()..moveTo(x0, y);
    if (top) {
      _goalSide(net, top: true, e: 0);
    } else {
      net.moveTo(x1, y);
      _goalSide(net, top: false, e: 0);
    }
    net.close();
    canvas.drawPath(net, Paint()..color = _white.withValues(alpha: .1));
    canvas.save();
    canvas.clipPath(net);
    final mesh = Paint()
      ..color = _white.withValues(alpha: .5)
      ..strokeWidth = .7;
    for (var k = -40.0; k < 100; k += 5) {
      canvas
        ..drawLine(
          Offset(x0 + k, y),
          Offset(x0 + k + d + 8, y + s * (d + 8)),
          mesh,
        )
        ..drawLine(
          Offset(x0 + k, y),
          Offset(x0 + k - d - 8, y + s * (d + 8)),
          mesh,
        );
    }
    canvas.restore();
    canvas.drawPath(
      net,
      Paint()
        ..color = _white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  // ----------------------------------------------------------------- people

  Offset _lerp(int i) {
    final a = scene.frame.xy, b = scene.next.xy, t = scene.between;
    return geometry.at(
      a[i * 2] + (b[i * 2] - a[i * 2]) * t,
      a[i * 2 + 1] + (b[i * 2 + 1] - a[i * 2 + 1]) * t,
      scene.mySide,
    );
  }

  void _players(Canvas canvas) {
    final f = scene.frame, n = scene.next, t = scene.between;
    final count = f.xy.length ~/ 2;
    final ball = geometry.at(
      f.ballX + (n.ballX - f.ballX) * t,
      f.ballY + (n.ballY - f.ballY) * t,
      scene.mySide,
    );
    final shadow = Paint()..color = const Color(0x4D081218);
    final alpha = 1 - .6 * scene.fade;
    final away = scene.rivalAway;
    Offset place(int i, bool mine) => mine || away == 0
        ? _lerp(i)
        : _lerp(i).translate(0, -_r.height * .6 * away);
    for (var i = 0; i < count; i++) {
      final mine = i ~/ 7 == scene.mySide;
      if (away > 0 && !mine) continue;
      canvas.drawOval(
        Rect.fromCenter(
          center: place(i, mine) + const Offset(2.5, 4),
          width: 17,
          height: 15,
        ),
        shadow,
      );
    }
    if (scene.showBall) {
      canvas.drawOval(
        Rect.fromCenter(
          center: ball + const Offset(2.5, 4),
          width: 14,
          height: 12,
        ),
        shadow,
      );
    }
    canvas.save();
    // The rival's players leave with their grass, not over the paper.
    final grass = _r.inflate(PitchGeometry.rim + PitchGeometry.goalDepth);
    final rivalClip = Rect.fromLTRB(
      grass.left,
      grass.top,
      grass.right,
      grass.top + grass.height * scene.rivalTo,
    );
    for (var i = 0; i < count; i++) {
      final mine = i ~/ 7 == scene.mySide;
      final p = place(i, mine);
      final clipped = away > 0 && !mine;
      if (clipped) {
        canvas
          ..save()
          ..clipRect(rivalClip);
      }
      final fill = (mine ? FbdColors.paper : FbdColors.accent).withValues(
        alpha: alpha * (mine ? 1 : 1 - away),
      );
      final hasBall = f.owner == i && scene.showBall;
      canvas
        ..drawCircle(p, 8, Paint()..color = fill)
        ..drawCircle(
          p,
          8,
          Paint()
            ..color =
                (hasBall
                        ? FbdColors.tierGold
                        : (mine ? FbdColors.ink : FbdColors.paper))
                    .withValues(alpha: alpha * (mine ? 1 : 1 - away))
            ..style = PaintingStyle.stroke
            ..strokeWidth = hasBall ? 3 : 1.6,
        );
      if (clipped) canvas.restore();
    }
    canvas.restore();
    if (!scene.showBall) return;
    final trail = scene.trail;
    for (var i = 1; i < trail.length; i++) {
      canvas.drawLine(
        geometry.at(trail[i - 1].dx, trail[i - 1].dy, scene.mySide),
        geometry.at(trail[i].dx, trail[i].dy, scene.mySide),
        Paint()
          ..color = _white.withValues(alpha: .75 * i / trail.length)
          ..strokeWidth = 1 + 6 * i / trail.length
          ..strokeCap = StrokeCap.round,
      );
    }
    paintBall(canvas, ball, f.inAir ? 9 : 7.5, scene.ballTurn);
  }

  @override
  bool shouldRepaint(PitchPainter oldDelegate) => true;
}

/// A football from above: white with a dark pentagon and patches around it.
void paintBall(Canvas canvas, Offset c, double r, double turn) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.drawCircle(Offset.zero, r, Paint()..color = const Color(0xFFFFFFFF));
  canvas.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..color = FbdColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .14,
  );
  canvas.clipPath(
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)),
  );
  canvas.rotate(turn);
  final ink = Paint()..color = FbdColors.ink;
  final pentagon = Path();
  for (var i = 0; i < 5; i++) {
    final a = i * 2 * pi / 5;
    final p = Offset(cos(a), sin(a)) * r * .36;
    i == 0 ? pentagon.moveTo(p.dx, p.dy) : pentagon.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(pentagon..close(), ink);
  final seam = Paint()
    ..color = FbdColors.ink
    ..strokeWidth = r * .09;
  for (var i = 0; i < 5; i++) {
    final a = i * 2 * pi / 5;
    canvas
      ..drawLine(
        Offset(cos(a), sin(a)) * r * .34,
        Offset(cos(a), sin(a)) * r,
        seam,
      )
      ..drawCircle(
        Offset(cos(a + pi / 5), sin(a + pi / 5)) * r * 1.08,
        r * .27,
        ink,
      );
  }
  canvas.restore();
}

/// The referee's whistle of the icon set: a circle, a straight mouthpiece and
/// one slot, our ink with a white frame. [size] is its width.
void paintWhistle(
  Canvas canvas,
  Offset center,
  double size, {
  double blow = 0,
}) {
  final k = size / 48;
  canvas.save();
  canvas.translate(center.dx - 26 * k, center.dy - 25 * k);
  canvas.scale(k);
  final body = Path()
    ..moveTo(16, 14)
    ..lineTo(40, 14)
    ..lineTo(40, 24)
    ..lineTo(26, 24)
    ..arcToPoint(
      const Offset(16, 14),
      radius: const Radius.circular(11),
      largeArc: true,
    );
  canvas
    ..drawPath(
      body,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    )
    ..drawPath(body, Paint()..color = FbdColors.ink)
    ..drawRect(
      const Rect.fromLTWH(24, 14, 5, 4),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  if (blow > 0) {
    final line = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square;
    final d = blow * 6 % 6;
    for (final a in [-.5, 0.0, .5]) {
      final dir = Offset(cos(a), sin(a));
      canvas.drawLine(
        Offset(45, 19) + dir * (3 + d),
        Offset(45, 19) + dir * (6 + d),
        line,
      );
    }
  }
  canvas.restore();
}
