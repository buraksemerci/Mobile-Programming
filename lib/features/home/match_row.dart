import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/outcome_medal.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/match_record.dart';

/// A past match as a small board. One with details is a button; an older one
/// only a row.
class MatchRow extends StatelessWidget {
  const MatchRow(this.match, {super.key, required this.onOpen});

  static const height = 74.0;

  final MatchRecord match;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final row = _row(match, context.text);
    if (!match.hasDetails) return row;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.select();
          onOpen();
        },
        child: row,
      ),
    );
  }

  /// The outcome and the rival's crest stick out
  /// of an ink bar, the score beside it.
  Widget _row(MatchRecord match, AppText words) {
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 20,
            right: 0,
            top: 12,
            height: 50,
            child: CustomPaint(painter: SlabPainter(FbdColors.ink, lip: 5)),
          ),
          Positioned(left: 0, top: 8, child: OutcomeMedal(match.outcome)),
          Positioned(
            left: 66,
            top: 4,
            child: Halo(
              color: FbdColors.ink,
              child: SizedBox(
                height: 64,
                width: 64 * ClubCrest.aspectRatio,
                child: ClubCrest(match.opponent, hasEdge: true),
              ),
            ),
          ),
          Positioned(
            left: 134,
            right: 14,
            top: 12,
            height: 50,
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(
                    nameUpperCase(match.opponent.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FbdText.titleM.copyWith(
                      fontSize: 16,
                      color: FbdColors.paper,
                    ),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PlainNumber('${match.goals}–${match.conceded}', size: 28),
                    if (match.hasPenalties)
                      Text(
                        '${words.penaltiesShort} ${match.penalties}–${match.penaltiesConceded}',
                        style: FbdText.labelS.copyWith(
                          color: FbdColors.tierGold,
                        ),
                      ),
                  ],
                ),
                if (match.hasDetails)
                  Text(
                    '›',
                    style: FbdText.titleM.copyWith(
                      color: FbdColors.disabledText,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
