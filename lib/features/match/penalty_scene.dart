import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/pitch_theme.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/pitch_lines.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/player_card.dart';
import '../../core/sim/match_result.dart';
import '../../core/sim/penalty_duel.dart';
import 'pitch_painter.dart';

/// Where the goal and the ball are on the screen, for both ways to look: over
/// the ball at the goal, or out of the goal at the ball.
class PenaltyLayout {
  PenaltyLayout(this.size, this.padding, {required this.isTaker})
    : goal = _goal(size, padding.top + rowsHeight, isTaker);

  /// The two rows of kicks at the top.
  static const rowsHeight = 98.0;

  final Size size;
  final EdgeInsets padding;
  final bool isTaker;
  final Rect goal;

  static Rect _goal(Size size, double top, bool isTaker) {
    final w = size.width, h = size.height;
    if (!isTaker) return Rect.fromLTRB(16, top + 18, w - 16, .78 * h);
    final width = min(.84 * w, 460.0);
    final from = max(top + 40, .23 * h);
    return Rect.fromLTWH((w - width) / 2, from, width, width * .47);
  }

  /// Where the grass begins.
  double get horizon => isTaker ? goal.bottom - 16 : .40 * size.height;

  Offset get spot =>
      Offset(size.width / 2, (isTaker ? .74 : .50) * size.height);
  double get spotRadius => isTaker ? 32 : 9;

  Offset centreOf(PenaltyZone zone) => Offset(
    goal.center.dx + zone.x * goal.width * (isTaker ? .35 : .31),
    goal.top + goal.height * (zone.isHigh ? .26 : (isTaker ? .82 : .74)),
  );

  Rect cellOf(PenaltyZone zone) => Rect.fromLTWH(
    goal.left + (zone.x + 1) * goal.width / 3,
    goal.top + (zone.isHigh ? 0 : goal.height / 2),
    goal.width / 3,
    goal.height / 2,
  );

  /// The part of the goal that [at] is in, or next to.
  PenaltyZone zoneAt(Offset at) => PenaltyZone.at(
    ((at.dx - goal.left) / (goal.width / 3)).floor().clamp(0, 2) - 1,
    isHigh: at.dy < goal.center.dy,
  );

  /// What a finger that moved by [drag] points at.
  PenaltyZone? aimOf(Offset drag) {
    if (drag.distance < 22) return null;
    if (!isTaker) return zoneAt(goal.center + Offset(drag.dx, drag.dy) * 1.8);
    // A flick from the ball: the longer it is, the higher the shot.
    final reach = spot.dy - goal.center.dy;
    return zoneAt(
      spot + Offset(drag.dx * 1.9, drag.dy * reach / (.13 * size.height)),
    );
  }
}

/// The parts of a kick, in milliseconds after both have chosen.
abstract final class PenaltyTimes {
  static const shot = 520.0, arrives = 900.0, over = 2300.0;
  static const diveFrom = 440.0, diveTo = 860.0;
}

/// One kick through the eyes of the player who is looking: he either takes it
/// or keeps it. A pure picture of the values it is given.
class PenaltyScene extends StatelessWidget {
  const PenaltyScene({
    super.key,
    required this.layout,
    required this.theme,
    required this.keeperKit,
    required this.taker,
    required this.takerKit,
    required this.idle,
    this.keeperFace,
    this.aim,
    this.left,
    this.isHinting = false,
    this.t,
    this.kick,
  });

  final PenaltyLayout layout;
  final PitchTheme theme;
  final Kit keeperKit;
  final String? keeperFace;
  final PlayerCard taker;
  final Kit takerKit;

  /// A clock that never stops, for everything that sways.
  final double idle;

  /// What the player points at, as he sees it.
  final PenaltyZone? aim;

  /// Time to choose, 1 to 0; null when there is nothing to choose.
  final double? left;

  /// Shows which way to swipe.
  final bool isHinting;

  /// Time in the kick once both have chosen, with its result.
  final double? t;
  final PenaltyKick? kick;

  bool get _isTaker => layout.isTaker;

  static double _part(double t, double from, double to, Curve curve) =>
      curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

  /// Where the shot goes, as this player sees it.
  PenaltyZone get _shot => _isTaker ? kick!.shot! : kick!.shot!.mirrored;
  PenaltyZone get _dive => _isTaker ? kick!.dive! : kick!.dive!.mirrored;

  Offset get _target {
    final at = layout.centreOf(_shot);
    if (!kick!.isWide) return at;
    final goal = layout.goal;
    return _shot.x == 0
        ? Offset(at.dx, goal.top - 34)
        : Offset(
            _shot.x < 0 ? goal.left - 20 : goal.right + 20,
            at.dy - (_shot.isHigh ? 40 : 10),
          );
  }

  bool get _isSaved => !kick!.scored && !kick!.isWide;

  /// Where the gloves end: on the ball for a save, otherwise where he dived.
  /// On the right place but beaten they are a little short of it.
  Offset get _gloveTarget {
    if (_isSaved) return _target;
    final at = layout.centreOf(_dive);
    if (_dive.x != _shot.x) return at;
    final short = _isTaker ? 30.0 : 66.0;
    return at + Offset(_dive.x == 0 ? short : -_dive.x * short, short * .8);
  }

  double get _flight => t == null
      ? 0
      : _part(t!, PenaltyTimes.shot, PenaltyTimes.arrives, Curves.easeOut);
  double get _diving => t == null
      ? 0
      : _part(
          t!,
          PenaltyTimes.diveFrom,
          PenaltyTimes.diveTo,
          Curves.easeOutCubic,
        );
  double get _after => t == null ? 0 : max(0, t! - PenaltyTimes.arrives);

  @override
  Widget build(BuildContext context) {
    // The ground shakes when the ball arrives.
    final shake = _after > 0 && !(kick?.isWide ?? false)
        ? sin(_after / 16) * 7 * exp(-_after / 110)
        : 0.0;
    return Transform.translate(
      offset: Offset(shake, shake / 2),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        fit: StackFit.expand,
        children: _isTaker ? _overTheBall() : _outOfTheGoal(),
      ),
    );
  }

  List<Widget> _overTheBall() => [
    CustomPaint(
      painter: _StadiumPainter(
        layout: layout,
        theme: theme,
        colours: [keeperKit.primary, takerKit.primary],
        idle: idle,
        cheer: kick?.scored ?? false ? _after : 0,
        net: (kick?.scored ?? false) && _after > 0 ? _target : null,
        after: _after,
      ),
    ),
    if (aim != null && t == null) _aimMark(),
    _keeper(),
    CustomPaint(painter: _TakerBallPainter(this)),
  ];

  List<Widget> _outOfTheGoal() => [
    CustomPaint(
      painter: _StadiumPainter(
        layout: layout,
        theme: theme,
        colours: [takerKit.primary, keeperKit.primary],
        idle: idle,
        cheer: _isSavedOrWide ? _after : 0,
        after: _after,
      ),
    ),
    _runner(),
    if (_flight == 0) CustomPaint(painter: _SpotBallPainter(layout, idle)),
    if (aim != null && t == null) _aimMark(),
    CustomPaint(painter: _FramePainter(layout.goal)),
    if (_flight > 0 && !_isSaved) CustomPaint(painter: _ComingBall(this)),
    ..._gloves(),
    // A ball that is held lies over the gloves.
    if (_flight > 0 && _isSaved) CustomPaint(painter: _ComingBall(this)),
    if (t == null) CustomPaint(painter: _KeeperTimer(this)),
  ];

  bool get _isSavedOrWide => kick != null && !kick!.scored;

  Widget _aimMark() => Positioned.fromRect(
    rect: layout.cellOf(aim!).deflate(4),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: FbdColors.tierGold.withValues(alpha: .32),
        border: Border.all(color: FbdColors.coinLight, width: 3),
      ),
    ),
  );

  // ------------------------------------------------------- the rival's keeper

  Widget _keeper() {
    final goal = layout.goal;
    final scale = goal.height / 172;
    // From the soles up, in his own measure.
    const height = 150.0, hands = 160.0;
    final sway = sin(idle / 260) * 9 * (1 - _diving);
    final hop = sin(idle / 130).abs() * 4 * (1 - _diving);
    final ready = Offset(goal.center.dx + sway, goal.bottom + 6 - hop);
    var feet = ready, angle = 0.0, reach = 0.0;
    if (kick != null) {
      final to = _gloveTarget;
      final side = (to.dx - goal.center.dx) / goal.width;
      // He lies in the air for the low corners and leans for the high ones.
      final end = side.abs() < .12
          ? 0.0
          : (_dive.isHigh ? .82 : 1.38) * side.sign;
      angle = end * _diving;
      reach = _diving;
      final low =
          side.abs() < .12 && !_dive.isHigh && !(_isSaved && _shot.isHigh);
      final body = low
          ? Offset(to.dx, goal.bottom + 6)
          : to - Offset(sin(end), -cos(end)) * hands * scale;
      feet = Offset.lerp(ready, body, _diving)!;
      if (low) reach = -_diving;
    }
    return Positioned(
      left: feet.dx - 100,
      top: feet.dy - 200,
      width: 200,
      height: 200,
      child: Transform.rotate(
        angle: angle,
        alignment: Alignment.bottomCenter,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.bottomCenter,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _LegsPainter(keeperKit, spread: 15 + 6 * _diving),
                ),
              ),
              Positioned(
                left: 58,
                top: 200 - height,
                width: 84,
                height: 80,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: KeeperPortrait(
                      kit: keeperKit,
                      width: 84,
                      face: keeperFace,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(painter: _ArmsPainter(keeperKit, reach)),
              ),
              for (final isLeft in [true, false])
                Positioned.fromRect(
                  rect: Rect.fromCenter(
                    center: _ArmsPainter.hand(reach, isLeft: isLeft),
                    width: 34,
                    height: 34,
                  ),
                  child: _glove(isLeft: isLeft, size: 34, ring: 3.5),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _glove({
    required bool isLeft,
    required double size,
    double ring = 5,
  }) => Halo(
    color: FbdColors.ink,
    width: ring,
    edge: 0,
    child: Transform.flip(
      flipX: isLeft,
      child: FbdIcon('glove', size: size, color: FbdColors.paper),
    ),
  );

  // ------------------------------------------------------------- my own hands

  List<Widget> _gloves() {
    const size = 104.0;
    final rest = Offset(
      layout.size.width / 2 + sin(idle / 420) * 5,
      layout.goal.bottom - 46 + sin(idle / 300) * 5,
    );
    var at = rest, apart = 62.0, turn = 0.0;
    if (kick != null) {
      final to = _gloveTarget;
      at = Offset.lerp(rest, to, _diving)!;
      apart = 62 - (_isSaved ? 24 : 10) * _diving;
      turn = (to.dx - rest.dx) / layout.size.width * 1.3 * _diving;
    } else if (aim != null) {
      final to = layout.centreOf(aim!);
      at = Offset.lerp(rest, to, .3)!;
      turn = (to.dx - rest.dx) / layout.size.width * .5;
    }
    return [
      for (final isLeft in [true, false])
        Positioned(
          left: at.dx + (isLeft ? -apart : apart) * cos(turn) - size / 2,
          top: at.dy + (isLeft ? -apart : apart) * sin(turn) - size / 2,
          width: size,
          height: size,
          child: Transform.rotate(
            angle: turn,
            child: _glove(isLeft: isLeft, size: size, ring: 7),
          ),
        ),
    ];
  }

  // --------------------------------------------------------- the rival's taker

  Widget _runner() {
    final run = t == null
        ? 0.0
        : _part(t!, 0, PenaltyTimes.shot, Curves.easeIn);
    final spot = layout.spot;
    // Four steps back and a little to the side; larger as he comes.
    final feet = Offset.lerp(
      spot + const Offset(-58, -20),
      spot + const Offset(-13, 7),
      run,
    )!;
    final scale = .62 + .14 * run;
    final stride = run > 0 && run < 1 ? sin(run * 15) : 0.0;
    final swing = t == null
        ? 0.0
        : _part(
            t!,
            PenaltyTimes.shot - 90,
            PenaltyTimes.shot + 60,
            Curves.easeOut,
          );
    return Positioned(
      left: feet.dx - 100,
      top: feet.dy - 200 - stride.abs() * 5 + (t == null ? sin(idle / 300) : 0),
      width: 200,
      height: 200,
      child: Transform.scale(
        scale: scale,
        alignment: Alignment.bottomCenter,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _LegsPainter(
                  takerKit,
                  spread: 11,
                  stride: stride,
                  swing: swing,
                ),
              ),
            ),
            Positioned(
              left: 58,
              top: 50,
              width: 84,
              height: 88,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: PlayerPortrait(taker, kit: takerKit, width: 84),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A line with the ink edge that everything here has.
void _limb(Canvas canvas, List<Offset> points, double width, Color colour) {
  final path = Path()..addPolygon(points, false);
  for (final (w, c) in [(width + 6, FbdColors.ink), (width, colour)]) {
    canvas.drawPath(
      path,
      Paint()
        ..color = c
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = w,
    );
  }
}

/// Shorts, legs, socks and boots under a portrait; the soles are at (100, 200)
/// of a 200 square.
class _LegsPainter extends CustomPainter {
  const _LegsPainter(
    this.kit, {
    required this.spread,
    this.stride = 0,
    this.swing = 0,
  });

  final Kit kit;
  final double spread;

  /// -1 to 1, which leg is in front.
  final double stride;

  /// 0 to 1, the right leg through the ball.
  final double swing;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in [-1.0, 1.0]) {
      final lift = max(0.0, s * stride) * 16 + (s > 0 ? swing * 14 : 0);
      final out = s > 0 ? swing * 16 : 0.0;
      final hip = Offset(100 + s * 11, 138);
      final knee = Offset(100 + s * (spread + 3) + out * .4, 164 - lift * .6);
      final foot = Offset(100 + s * spread + out, 193 - lift);
      _limb(canvas, [hip, knee], 11, FbdColors.paper);
      _limb(canvas, [knee + const Offset(0, 6), foot], 10, kit.secondary);
      _limb(canvas, [foot, foot + Offset(s * 6, 2)], 7, FbdColors.ink);
      _limb(canvas, [hip, Offset.lerp(hip, knee, .5)!], 19, FbdColors.ink);
    }
  }

  @override
  bool shouldRepaint(_LegsPainter old) =>
      old.stride != stride || old.swing != swing || old.spread != spread;
}

/// Sleeves from the shoulders to the gloves of the keeper.
class _ArmsPainter extends CustomPainter {
  const _ArmsPainter(this.kit, this.reach);

  final Kit kit;

  /// 0 ready, 1 stretched over his head, -1 down between his feet.
  final double reach;

  static Offset hand(double reach, {required bool isLeft}) {
    final s = isLeft ? -1.0 : 1.0;
    final ready = Offset(100 + s * 56, 112);
    final end = reach < 0
        ? Offset(100 + s * 16, 172)
        : Offset(100 + s * 17, 72 - 34);
    return Offset.lerp(ready, end, reach.abs())!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final isLeft in [true, false]) {
      final s = isLeft ? -1.0 : 1.0;
      final shoulder = Offset(100 + s * 29, 104);
      final to = hand(reach, isLeft: isLeft);
      final elbow =
          Offset.lerp(shoulder, to, .5)! +
          Offset(s * 11 * (1 - reach.abs() * .4), 5);
      _limb(canvas, [shoulder, elbow, to], 13, kit.primary);
    }
  }

  @override
  bool shouldRepaint(_ArmsPainter old) => old.reach != reach;
}

/// The stand, the boards, the grass and, for the taker, the goal.
class _StadiumPainter extends CustomPainter {
  const _StadiumPainter({
    required this.layout,
    required this.theme,
    required this.colours,
    required this.idle,
    required this.cheer,
    required this.after,
    this.net,
  });

  final PenaltyLayout layout;
  final PitchTheme theme;

  /// The shirts in the stand.
  final List<Color> colours;
  final double idle, cheer, after;

  /// Where the ball went into the net.
  final Offset? net;

  static const _line = Color(0xB8FFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, y0 = layout.horizon;
    canvas.drawRect(Offset.zero & size, Paint()..color = FbdColors.ink);
    _crowd(canvas, w, y0 - 26);
    // Boards.
    canvas
      ..drawRect(
        Rect.fromLTWH(0, y0 - 28, w, 28),
        Paint()..color = FbdColors.accent,
      )
      ..drawRect(
        Rect.fromLTWH(0, y0 - 28, w, 3),
        Paint()..color = FbdColors.paper,
      );
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, y0 - 25, w, 25));
    for (var x = -20.0; x < w + 20; x += 46) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y0)
          ..lineTo(x + 14, y0 - 25)
          ..lineTo(x + 26, y0 - 25)
          ..lineTo(x + 12, y0)
          ..close(),
        Paint()..color = FbdColors.ink.withValues(alpha: .3),
      );
    }
    canvas.restore();
    // Grass: the stripes get wider as they come closer.
    var y = y0, step = 15.0;
    for (var i = 0; y < h; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, w, step + .5),
        Paint()..color = i.isEven ? theme.light : theme.dark,
      );
      y += step;
      step *= 1.34;
    }
    paintPitchDots(canvas, Rect.fromLTRB(0, y0, w, h), const Color(0x33081410));
    layout.isTaker ? _goal(canvas, size) : _box(canvas, size);
  }

  void _crowd(Canvas canvas, double w, double bottom) {
    const row = 19.0, gap = 22.0;
    final jump = cheer > 0 ? exp(-cheer / 900) : 0.0;
    // The back rows first, so that every head is in front of a shirt.
    for (var i = (bottom / row).ceil(); i >= 0; i--) {
      final y = bottom - 6 - i * row;
      for (var j = -1; j * gap < w + gap; j++) {
        final n = (i * 31 + j * 17 + i * j) % 7;
        final up =
            sin(idle / 420 + n) * 1.2 -
            sin(cheer / 70 + n * 1.7).abs() * 9 * jump;
        final at = Offset(j * gap + (i.isOdd ? gap / 2 : 0), y + up);
        final colour = n < 3
            ? colours[0]
            : n < 5
            ? colours[1]
            : FbdColors.textSecondary;
        // Darker towards the back.
        final shade = Color.lerp(
          colour,
          FbdColors.ink,
          (.3 + i * .045).clamp(0, .85),
        )!;
        final skin = Color.lerp(
          FbdColors.paper,
          FbdColors.ink,
          (.25 + i * .05).clamp(0, .88),
        )!;
        canvas
          ..drawOval(
            Rect.fromCenter(
              center: at + const Offset(0, 14),
              width: 20,
              height: 17,
            ),
            Paint()..color = shade,
          )
          ..drawCircle(at, 5.4, Paint()..color = skin);
      }
    }
  }

  /// Seen from the goal: its line at my feet, the six-yard box and the spot.
  void _box(Canvas canvas, Size size) {
    final w = size.width, y0 = layout.horizon;
    final line = Paint()
      ..color = _line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final far = layout.spot.dy + 60, near = layout.goal.bottom + 12;
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: layout.spot + const Offset(0, 8),
          width: 16,
          height: 6,
        ),
        Paint()..color = _line,
      )
      ..drawPath(
        Path()
          ..moveTo(-w * .25, near)
          ..lineTo(w * .16, far)
          ..lineTo(w * .84, far)
          ..lineTo(w * 1.25, near),
        line,
      )
      ..drawLine(Offset(0, y0 + 34), Offset(w, y0 + 34), line..strokeWidth = 2)
      ..drawLine(Offset(0, near), Offset(w, near), line..strokeWidth = 5);
  }

  void _goal(Canvas canvas, Size size) {
    final w = size.width, goal = layout.goal;
    final line = Paint()
      ..color = _line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final near = goal.bottom + (layout.spot.dy - goal.bottom) * .42;
    canvas
      ..drawLine(Offset(0, goal.bottom), Offset(w, goal.bottom), line)
      ..drawPath(
        Path()
          ..moveTo(goal.left - 14, goal.bottom)
          ..lineTo(-w * .1, near)
          ..lineTo(w * 1.1, near)
          ..lineTo(goal.right + 14, goal.bottom),
        line,
      )
      ..drawOval(
        Rect.fromCenter(
          center: layout.spot + const Offset(0, 26),
          width: 40,
          height: 13,
        ),
        Paint()..color = _line,
      )
      ..drawRect(goal, Paint()..color = const Color(0x77081410));
    final wave = net == null
        ? 0.0
        : 15 * sin(after / 75) * exp(-after / 380) + 9 * exp(-after / 900);
    final rope = Paint()
      ..color = const Color(0x88FFFFFF)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    Offset pushed(Offset p) {
      if (net == null) return p;
      final from = p - net!;
      final d2 = from.distanceSquared;
      return p + from / (from.distance + 8) * wave * exp(-d2 / 2600);
    }

    canvas.save();
    canvas.clipRect(goal);
    for (final isUp in [true, false]) {
      final length = isUp ? goal.width : goal.height;
      final along = isUp ? goal.height : goal.width;
      for (var a = 0.0; a <= length; a += 15) {
        final path = Path();
        for (var b = 0.0; b <= along + 6; b += 6) {
          final p = pushed(goal.topLeft + (isUp ? Offset(a, b) : Offset(b, a)));
          b == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, rope);
      }
    }
    canvas.restore();
    _posts(canvas, goal, 8);
  }

  @override
  bool shouldRepaint(_StadiumPainter old) => true;
}

void _posts(Canvas canvas, Rect goal, double width) {
  final frame = Path()
    ..moveTo(goal.left, goal.bottom)
    ..lineTo(goal.left, goal.top)
    ..lineTo(goal.right, goal.top)
    ..lineTo(goal.right, goal.bottom);
  for (final (w, colour) in [
    (width + 5, FbdColors.ink),
    (width, const Color(0xFFFFFFFF)),
  ]) {
    canvas.drawPath(
      frame,
      Paint()
        ..color = colour
        ..strokeWidth = w
        ..style = PaintingStyle.stroke,
    );
  }
}

/// The goal round the keeper who looks out of it.
class _FramePainter extends CustomPainter {
  const _FramePainter(this.goal);

  final Rect goal;

  @override
  void paint(Canvas canvas, Size size) => _posts(
    canvas,
    Rect.fromLTRB(goal.left, goal.top, goal.right, goal.bottom + 12),
    13,
  );

  @override
  bool shouldRepaint(_FramePainter old) => old.goal != goal;
}

void _shadow(Canvas canvas, Offset at, double r, double alpha) =>
    canvas.drawOval(
      Rect.fromCenter(center: at, width: r * 2, height: r * .6),
      Paint()..color = Color.fromRGBO(8, 20, 16, alpha),
    );

/// How much time is left, as a ring that empties.
void _ring(Canvas canvas, Offset c, double r, double left) {
  final box = Rect.fromCircle(center: c, radius: r);
  final late = left < .3;
  canvas
    ..drawCircle(
      c,
      r,
      Paint()
        ..color = FbdColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    )
    ..drawArc(
      box,
      -pi / 2,
      2 * pi * left,
      false,
      Paint()
        ..color = late ? FbdColors.accent : FbdColors.tierGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
}

/// Arrows that run the way to swipe.
void _chevrons(Canvas canvas, Offset from, Offset way, double idle) {
  final u = way / way.distance, n = Offset(-u.dy, u.dx);
  for (var i = 0; i < 3; i++) {
    final p = (idle / 900 + i / 3) % 1;
    final c = from + way * p;
    final path = Path()
      ..moveTo((c + n * 13 - u * 9).dx, (c + n * 13 - u * 9).dy)
      ..lineTo(c.dx, c.dy)
      ..lineTo((c - n * 13 - u * 9).dx, (c - n * 13 - u * 9).dy);
    final alpha = sin(p * pi);
    for (final (w, colour) in [
      (12.0, FbdColors.ink),
      (6.0, FbdColors.coinLight),
    ]) {
      canvas.drawPath(
        path,
        Paint()
          ..color = colour.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w,
      );
    }
  }
}

/// The ball at the taker's feet, with the time round it, and its flight.
class _TakerBallPainter extends CustomPainter {
  const _TakerBallPainter(this.s);

  final PenaltyScene s;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = s.layout, spot = layout.spot, r = layout.spotRadius;
    final f = s._flight;
    if (f == 0) {
      _shadow(canvas, spot + Offset(0, r * .92), r, .4);
      if (s.left case final left?) _ring(canvas, spot, r + 15, left);
      if (s.isHinting && s.aim == null) {
        // To each corner in turn.
        final side = (s.idle / 1800).floor().isEven ? -1.0 : 1.0;
        _chevrons(
          canvas,
          spot + Offset(side * 22, -r - 26),
          Offset(side * 74, -118),
          s.idle,
        );
      }
      if (s.aim case final aim? when s.t == null) {
        final to = layout.centreOf(aim);
        for (var k = 1; k < 9; k++) {
          final p = Offset.lerp(spot, to, k / 9)!;
          canvas.drawCircle(
            p - Offset(0, sin(k / 9 * pi) * 26),
            6.5 - k * .4,
            Paint()..color = FbdColors.coinLight,
          );
        }
      }
      return paintBall(canvas, spot, r, 0);
    }
    final to = s._target;
    final isIn = s.kick!.scored;
    var at = Offset.lerp(spot, to, f)!;
    at -= Offset(0, sin(f * pi) * 34);
    final after = s._after;
    // In the net it drops to the ground; wide it flies on.
    if (isIn && after > 180) {
      final drop = Curves.bounceOut.transform(min(1, (after - 180) / 650));
      at = Offset(at.dx, at.dy + (layout.goal.bottom - 12 - at.dy) * drop);
    } else if (s.kick!.isWide) {
      final far = min(1.0, after / 500);
      at += (to - spot) * .05 * far;
    }
    final small = r + (12 - r) * f;
    _shadow(
      canvas,
      Offset(at.dx, spot.dy + r + (layout.goal.bottom - spot.dy - r) * f),
      small,
      .3,
    );
    if (after == 0) {
      // Speed.
      for (var k = 1; k < 6; k++) {
        final g = max(0.0, f - k * .05);
        canvas.drawCircle(
          Offset.lerp(spot, to, g)! - Offset(0, sin(g * pi) * 34),
          (r + (12 - r) * g) * .8,
          Paint()
            ..color = const Color(0xFFFFFFFF).withValues(alpha: .2 - k * .03),
        );
      }
    }
    paintBall(canvas, at, small, f * 11 + min(after, 800) / 160);
  }

  @override
  bool shouldRepaint(_TakerBallPainter old) => true;
}

/// The ball that waits on the far spot.
class _SpotBallPainter extends CustomPainter {
  const _SpotBallPainter(this.layout, this.idle);

  final PenaltyLayout layout;
  final double idle;

  @override
  void paint(Canvas canvas, Size size) {
    _shadow(canvas, layout.spot + const Offset(0, 8), 9, .4);
    paintBall(canvas, layout.spot, layout.spotRadius, 0);
  }

  @override
  bool shouldRepaint(_SpotBallPainter old) => false;
}

/// The ball on its way to the keeper: it grows until it is there.
class _ComingBall extends CustomPainter {
  const _ComingBall(this.s);

  final PenaltyScene s;

  @override
  void paint(Canvas canvas, Size size) {
    final f = s._flight, after = s._after, spot = s.layout.spot;
    // What is near moves faster on the screen.
    final near = f * f;
    var at = Offset.lerp(spot, s._target, .25 * f + .75 * near)!;
    at -= Offset(0, sin(f * pi) * 22);
    var r = s.layout.spotRadius + (43 - 9) * near;
    if (!s._isSaved && after > 0) {
      // Past me.
      final past = min(1.0, after / 260);
      if (past == 1) return;
      r += 70 * past;
      at += (s._target - s.layout.goal.center) * .35 * past;
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, 1 - past),
      );
      paintBall(canvas, at, r, f * 11);
      return canvas.restore();
    }
    for (var k = 1; k < 5 && after == 0; k++) {
      final g = max(0.0, f - k * .06);
      canvas.drawCircle(
        Offset.lerp(spot, s._target, .25 * g + .75 * g * g)! -
            Offset(0, sin(g * pi) * 22),
        (9 + 34 * g * g) * .8,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: .2 - k * .04),
      );
    }
    paintBall(canvas, at, r, f * 11);
  }

  @override
  bool shouldRepaint(_ComingBall old) => true;
}

/// The time to choose and the way to swipe, between the gloves.
class _KeeperTimer extends CustomPainter {
  const _KeeperTimer(this.s);

  final PenaltyScene s;

  @override
  void paint(Canvas canvas, Size size) {
    final goal = s.layout.goal;
    final c = Offset(size.width / 2, goal.bottom - 46);
    if (s.left case final left?) _ring(canvas, c, 17, left);
    if (!s.isHinting || s.aim != null) return;
    final side = (s.idle / 1800).floor().isEven ? -1.0 : 1.0;
    _chevrons(
      canvas,
      c + Offset(side * 30, -66),
      Offset(side * 84, -96),
      s.idle,
    );
  }

  @override
  bool shouldRepaint(_KeeperTimer old) => true;
}
