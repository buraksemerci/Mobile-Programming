import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../core/models/club.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';

/// Both crests with the goals between them, mine on the left.
class Scoreboard extends StatelessWidget {
  const Scoreboard({
    super.key,
    required this.clubs,
    required this.me,
    required this.result,
    this.minute = 90,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final MatchResult result;
  final int minute;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      _crest(me),
      Text(
        '${result.goals(me, minute: minute)} – '
        '${result.goals(me.other, minute: minute)}',
        style: FbdText.rating.copyWith(color: FbdColors.paper),
      ),
      _crest(me.other),
    ],
  );

  Widget _crest(Side side) =>
      SizedBox(height: 76, child: ClubCrest(clubs[side]!, hasEdge: true));
}

/// A row of dots for each side: filled when scored, crossed when missed.
class PenaltyDots extends StatelessWidget {
  const PenaltyDots({
    super.key,
    required this.clubs,
    required this.me,
    required this.kicks,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final List<PenaltyKick> kicks;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 10,
    children: [
      for (final side in [me, me.other])
        Row(
          children: [
            SizedBox(
              width: 64,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  clubs[side]!.code,
                  style: FbdText.titleM.copyWith(color: _color(side)),
                ),
              ),
            ),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kick in kicks)
                    if (kick.side == side) _dot(kick),
                ],
              ),
            ),
          ],
        ),
    ],
  );

  Color _color(Side side) => side == me ? FbdColors.ink : FbdColors.accent;

  Widget _dot(PenaltyKick kick) => Semantics(
    label: kick.scored ? 'Scored' : 'Missed',
    child: Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: kick.scored ? _color(kick.side) : FbdColors.raised,
        border: Border.all(color: _color(kick.side), width: 2.5),
      ),
      child: kick.scored
          ? null
          : Icon(Icons.close, size: 18, color: _color(kick.side)),
    ),
  );
}
