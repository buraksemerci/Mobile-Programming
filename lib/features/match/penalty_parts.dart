import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/squad_card.dart';
import '../../core/models/club.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';
import '../pack/pack_view.dart';

/// A crest, the kicks so far and the goals of one side on an ink strip.
class PenaltyRow extends StatelessWidget {
  const PenaltyRow({
    super.key,
    required this.club,
    required this.kicks,
    required this.side,
    required this.isMine,
    required this.round,
  });

  final Club club;

  /// The kicks of both sides that have a result.
  final List<PenaltyKick> kicks;
  final Side side;
  final bool isMine;

  /// The round that is being played, from 1.
  final int round;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final k in kicks)
        if (k.side == side) k,
    ];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 14,
          right: 0,
          top: 0,
          bottom: 0,
          child: InkBar(),
        ),
        Positioned(
          left: 0,
          top: -4,
          height: 44,
          width: 44 * ClubCrest.aspectRatio,
          child: ClubCrest(club, hasEdge: true),
        ),
        Positioned(
          left: 50,
          right: 46,
          top: 0,
          bottom: 0,
          child: CustomPaint(
            painter: _DotsPainter(
              shown,
              // At least five, one more for every round the series goes on.
              max(5, round),
              isMine ? FbdColors.paper : FbdColors.accent,
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: 0,
          bottom: 0,
          child: Center(
            child: PlainNumber(
              '${shown.where((k) => k.scored).length}',
              size: 28,
              color: FbdColors.tierGold,
            ),
          ),
        ),
      ],
    );
  }
}

/// The taker's card and name at the bottom, from his own edge: mine on the
/// left in ink, the rival's on the right in red.
class PenaltyTaker extends StatelessWidget {
  const PenaltyTaker({
    super.key,
    required this.card,
    required this.club,
    required this.isMine,
    required this.width,
    required this.shown,
    this.bottom = 10,
  });

  final PlayerCard card;
  final Club club;
  final bool isMine;
  final double width, bottom;

  /// 0 past the edge, 1 in place.
  final double shown;

  @override
  Widget build(BuildContext context) {
    final cardSize = SquadCard.size * .86;
    final place = 14 - (1 - shown) * (width + 14);
    return Positioned(
      left: isMine ? place : null,
      right: isMine ? null : place,
      bottom: bottom,
      width: width,
      height: cardSize.height,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 40,
              color: isMine ? FbdColors.ink : FbdColors.accent,
              padding: EdgeInsets.only(
                left: isMine ? cardSize.width + 10 : 10,
                right: isMine ? 10 : cardSize.width + 10,
              ),
              alignment: isMine ? Alignment.centerLeft : Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  nameUpperCase(card.name.split(' ').last),
                  style: FbdText.titleM.copyWith(color: FbdColors.paper),
                ),
              ),
            ),
          ),
          Positioned(
            left: isMine ? 0 : null,
            right: isMine ? null : 0,
            bottom: 0,
            child: SizedBox.fromSize(
              size: cardSize,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox.fromSize(
                  size: SquadCard.size,
                  child: SquadCard(card, kit: Kit.of(club)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// GOAL, SAVED or OUT: gold when it is good for me, light when it is not.
class PenaltyWord extends StatelessWidget {
  const PenaltyWord({
    super.key,
    required this.kick,
    required this.isGood,
    required this.top,
    required this.shown,
    this.size = 52,
  });

  final PenaltyKick kick;
  final bool isGood;
  final double top, size;

  /// Its scale, 0 to 1.
  final double shown;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: top,
    height: size + 28,
    child: IgnorePointer(
      child: Center(
        child: Transform.scale(
          scale: max(0, shown),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              kick.scored
                  ? context.text.goal
                  : kick.isWide
                  ? context.text.wide
                  : context.text.saved,
              style: outlined(
                FbdText.titleL.copyWith(
                  fontSize: size,
                  color: isGood ? FbdColors.tierGold : FbdColors.paper,
                ),
                width: 10,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The end of the series: the winner's crest comes up over the goal with the
/// score of the kicks under it.
class PenaltyFinale extends StatelessWidget {
  const PenaltyFinale({
    super.key,
    required this.clubs,
    required this.me,
    required this.kicks,
    required this.ms,
  });

  /// How long it takes until everything stands.
  static const lengthMs = 2600.0;

  final Map<Side, Club> clubs;
  final Side me;
  final List<PenaltyKick> kicks;

  /// Since the last kick was over.
  final double ms;

  @override
  Widget build(BuildContext context) {
    int goals(Side side) =>
        kicks.where((k) => k.side == side && k.scored).length;
    final isWon = goals(me) > goals(me.other);
    double part(double from, double length, Curve curve) =>
        curve.transform(((ms - from) / length).clamp(0.0, 1.0));
    final colour = isWon ? FbdColors.tierGold : FbdColors.paper;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final middle = Offset(w / 2, h * .42);
          final band = part(0, 420, Curves.easeOutCubic);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: FbdColors.ink.withValues(alpha: .55 * band),
                ),
              ),
              // A band in from my side, behind the crest.
              Positioned(
                left: (isWon ? -1 : 1) * w * (1 - band),
                top: middle.dy - 62,
                width: w,
                height: 124,
                child: InkBar(color: isWon ? FbdColors.accent : FbdColors.ink),
              ),
              if (isWon && ms > 420)
                Positioned.fill(
                  child: CustomPaint(
                    painter: PackBurst(
                      middle,
                      ((ms - 420) % 1300 / 1300).clamp(0, 1),
                      110,
                    ),
                  ),
                ),
              Positioned(
                left: middle.dx - 80,
                top: middle.dy - 96,
                width: 160,
                height: 192,
                child: Transform.scale(
                  scale: part(200, 900, Curves.elasticOut),
                  child: Halo(
                    color: isWon ? FbdColors.accent : FbdColors.ink,
                    width: 9,
                    child: ClubCrest(
                      clubs[isWon ? me : me.other]!,
                      hasEdge: true,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: middle.dy + 112,
                height: 70,
                child: Transform.translate(
                  offset: Offset(
                    (w + 40) * (1 - part(500, 450, Curves.easeOutCubic)),
                    0,
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isWon ? context.text.youWin : context.text.youLose,
                        style: outlined(
                          FbdText.titleL.copyWith(fontSize: 56, color: colour),
                          width: 11,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: middle.dy + 184,
                child: Transform.scale(
                  scale: part(850, 350, Curves.easeOutBack),
                  child: Center(
                    child: OutlinedNumber(
                      '${goals(me)} – ${goals(me.other)}',
                      size: 40,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One place for each kick: full for a goal, crossed for a save, empty and
/// grey for one not taken yet. They get smaller when they do not fit.
class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.kicks, this.places, this.colour);

  final List<PenaltyKick> kicks;
  final int places;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 7.0;
    final d = min(22.0, (size.width - gap * (places - 1)) / places);
    final r = d / 2;
    for (var i = 0; i < places; i++) {
      final c = Offset(r + i * (d + gap), size.height / 2);
      if (i >= kicks.length) {
        canvas.drawCircle(c, r - 1, _ring(FbdColors.textSecondary, d));
      } else if (kicks[i].scored) {
        canvas.drawCircle(c, r, Paint()..color = colour);
      } else {
        final ring = _ring(colour, d);
        final k = r * .42;
        canvas
          ..drawCircle(c, r - 1, ring)
          ..drawLine(c + Offset(-k, -k), c + Offset(k, k), ring)
          ..drawLine(c + Offset(k, -k), c + Offset(-k, k), ring);
      }
    }
  }

  Paint _ring(Color colour, double d) => Paint()
    ..color = colour
    ..style = PaintingStyle.stroke
    ..strokeWidth = max(1.2, d * .09);

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.kicks.length != kicks.length ||
      old.places != places ||
      old.colour != colour;
}
