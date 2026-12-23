import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/pitch_theme.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/pitch_lines.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';
import 'penalty_kicks.dart';
import 'penalty_parts.dart';
import 'pitch_painter.dart';

/// The shoot-out in front of the goal, kick by kick: the taker comes in, the
/// ball goes, the keeper dives. Everything follows from [ms], the time since
/// the last whistle, so both phones show the same moment.
class PenaltyShootout extends StatelessWidget {
  const PenaltyShootout({
    super.key,
    required this.clubs,
    required this.me,
    required this.kicks,
    required this.players,
    required this.theme,
    required this.ms,
    this.keeper,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final List<PenaltyKick> kicks;

  /// Every card in the match, by id.
  final Map<String, PlayerCard> players;
  final PitchTheme theme;
  final double ms;

  /// My own keeper.
  final KeeperLook? keeper;

  /// The scene comes down from the top after the whistle.
  static const _dropAt = 900.0, _dropMs = 600.0;

  static double _ease(double u, Curve curve) =>
      curve.transform(u.clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    if (ms < _dropAt || kicks.isEmpty) return const SizedBox.shrink();
    final drop = _ease((ms - _dropAt) / _dropMs, Curves.easeOutCubic);
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          return Transform.translate(
            offset: Offset(0, -(1 - drop) * size.height),
            child: SizedBox.fromSize(size: size, child: _scene(size)),
          );
        },
      ),
    );
  }

  Widget _scene(Size size) {
    final w = size.width, h = size.height;
    final goal = Rect.fromLTRB(.08 * w, .22 * h, .92 * w, .52 * h);
    final n = kicks.length;
    final (number, t) = PenaltyClock.at(ms, n);
    final kick = kicks[number];
    final plan = PenaltyKickPlan.of(kick, number);
    final decided = PenaltyClock.decided(ms, n);
    final isOver = t >= PenaltyClock.arrivesAt;

    // The keeper sways on the line, then dives.
    final sway = sin(min(t, 840) / 1000 * 7) * 7;
    final dive = _ease((t - 840) / 380, Curves.easeOutCubic);
    Offset keeperAt(double dive) => Offset(
      w / 2 + sway * (1 - dive) + dive * plan.keeperX * .27 * goal.width,
      goal.bottom - 40 - dive * plan.keeperY * .26 * goal.height,
    );
    final keeper = keeperAt(dive);
    final turn = dive * plan.keeperX * .9;

    // Where the ball goes: into the net, or between the gloves.
    final Offset target;
    if (kick.scored) {
      target = Offset(
        goal.center.dx + plan.ballX * .36 * goal.width,
        goal.bottom - 22 - plan.ballY * .52 * goal.height,
      );
    } else {
      final a = plan.keeperX * .9;
      target = keeperAt(1) + Offset(sin(a), -cos(a)) * 60;
    }
    final flight = _ease(
      (t - PenaltyClock.shotAt) /
          (PenaltyClock.arrivesAt - PenaltyClock.shotAt),
      Curves.easeOut,
    );
    final spot = Offset(w / 2, .76 * h);
    final ball = Offset.lerp(spot, target, flight)!;

    var wave = 0.0;
    if (kick.scored && isOver) {
      final s = (t - PenaltyClock.arrivesAt) / 1000;
      wave = 9 * sin(13 * s) * exp(-2.6 * s);
    }

    final keeperClub = clubs[kick.side.other]!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _GoalPainter(
              theme: theme,
              goal: goal,
              spot: spot + const Offset(0, 16),
              wave: wave,
              waveAt: target,
            ),
          ),
        ),
        _atKeeper(
          keeper,
          turn,
          ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: double.infinity,
              child: KeeperPortrait(
                kit: Kit.of(keeperClub),
                width: 92,
                face: kick.side == me ? null : this.keeper?.face,
              ),
            ),
          ),
        ),
        _atKeeper(keeper, turn, _gloves(dive, kick.scored)),
        // In front of the gloves, so a saved ball shows between them.
        Positioned.fill(
          child: CustomPaint(
            painter: _BallPainter(ball, 22 - 9 * flight, flight * 9),
          ),
        ),
        for (final (row, side) in [me, me.other].indexed)
          Positioned(
            left: 10,
            right: 10,
            top: row == 0 ? 10 : 52,
            height: 36,
            child: PenaltyRow(
              club: clubs[side]!,
              kicks: kicks.take(decided).toList(),
              side: side,
              isMine: side == me,
              round: number ~/ 2 + 1,
            ),
          ),
        if (players[kick.playerId] case final card?)
          PenaltyTaker(
            card: card,
            club: clubs[kick.side]!,
            isMine: kick.side == me,
            width: .62 * w - 14,
            shown:
                _ease(t / 380, Curves.easeOutCubic) -
                _ease((t - 1940) / 260, Curves.easeInCubic),
          ),
        if (isOver)
          PenaltyWord(
            kick: kick,
            isGood: (kick.side == me) == kick.scored,
            top: .57 * h - 40,
            shown: _ease(
              (t - PenaltyClock.arrivesAt) / 220,
              Curves.easeOutBack,
            ),
          ),
      ],
    );
  }

  /// [child] in the 92 × 80 box of the keeper, centred on [at], turned.
  Widget _atKeeper(Offset at, double turn, Widget child) => Positioned(
    left: at.dx - 46,
    top: at.dy - 40,
    width: 92,
    height: 80,
    child: Transform.rotate(angle: turn, child: child),
  );

  /// Beside him while he waits, over his head as he dives: together round
  /// the ball for a save, apart when he is beaten.
  Widget _gloves(double dive, bool beaten) {
    final side = -24 + ((beaten ? -4 : 13) + 24) * dive;
    final top = 40 - 76 * dive;
    Widget glove({required bool isLeft}) => Halo(
      color: FbdColors.ink,
      edge: 0,
      child: Transform.flip(
        flipX: isLeft,
        child: const FbdIcon('glove', size: 32, color: FbdColors.paper),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(left: side, top: top, child: glove(isLeft: true)),
        Positioned(right: side, top: top, child: glove(isLeft: false)),
      ],
    );
  }
}

/// Grass, goal line, penalty spot and the goal with its net.
class _GoalPainter extends CustomPainter {
  const _GoalPainter({
    required this.theme,
    required this.goal,
    required this.spot,
    required this.wave,
    required this.waveAt,
  });

  final PitchTheme theme;
  final Rect goal;
  final Offset spot;

  /// How far the net is pushed up where the ball went in.
  final double wave;
  final Offset waveAt;

  static const _line = Color(0x9EFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final stripe = size.height / 10;
    for (var i = 0; i < 10; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripe, size.width, stripe + .5),
        Paint()..color = i.isEven ? theme.dark : theme.light,
      );
    }
    paintPitchDots(canvas, area, const Color(0x33081410));
    canvas
      ..drawLine(
        Offset(0, goal.bottom),
        Offset(size.width, goal.bottom),
        Paint()
          ..color = _line
          ..strokeWidth = 3,
      )
      ..drawCircle(spot, 5, Paint()..color = _line)
      ..drawRect(goal, Paint()..color = const Color(0x55081410));

    final net = Paint()
      ..color = const Color(0x99FFFFFF)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.save();
    canvas.clipRect(goal);
    for (var x = goal.left; x <= goal.right; x += 14) {
      canvas.drawLine(Offset(x, goal.top), Offset(x, goal.bottom), net);
    }
    for (var y = goal.top; y <= goal.bottom; y += 14) {
      final rope = Path();
      for (var x = goal.left; x <= goal.right + 4; x += 4) {
        final d2 = (Offset(x, y) - waveAt).distanceSquared;
        final p = Offset(x, y - wave * exp(-d2 / 1800));
        x == goal.left ? rope.moveTo(p.dx, p.dy) : rope.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(rope, net);
    }
    canvas.restore();

    final frame = Path()
      ..moveTo(goal.left, goal.bottom)
      ..lineTo(goal.left, goal.top)
      ..lineTo(goal.right, goal.top)
      ..lineTo(goal.right, goal.bottom);
    for (final (width, colour) in [
      (13.0, FbdColors.ink),
      (8.0, const Color(0xFFFFFFFF)),
    ]) {
      canvas.drawPath(
        frame,
        Paint()
          ..color = colour
          ..strokeWidth = width
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_GoalPainter old) =>
      old.theme != theme ||
      old.goal != goal ||
      old.wave != wave ||
      old.waveAt != waveAt;
}

class _BallPainter extends CustomPainter {
  const _BallPainter(this.at, this.radius, this.turn);

  final Offset at;
  final double radius, turn;

  @override
  void paint(Canvas canvas, Size size) => paintBall(canvas, at, radius, turn);

  @override
  bool shouldRepaint(_BallPainter old) =>
      old.at != at || old.radius != radius || old.turn != turn;
}
