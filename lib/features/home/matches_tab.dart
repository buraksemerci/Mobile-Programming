import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/outcome_medal.dart';
import '../../app/widgets/score_board.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';

/// T2 · past matches, newest first.
class MatchesTab extends StatelessWidget {
  const MatchesTab({super.key, required this.store, required this.onOpen});

  final GameStore store;

  /// Told the match with details that was tapped.
  final ValueChanged<MatchRecord> onOpen;

  @override
  Widget build(BuildContext context) {
    final matches = store.matches;
    if (matches.isEmpty) {
      return Center(
        child: Text(
          context.text.noMatches,
          style: FbdText.titleM.copyWith(color: FbdColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      itemCount: matches.length,
      itemBuilder: (context, index) => StageSlide(
        from: index.isEven ? AxisDirection.left : AxisDirection.right,
        delay: (index * .05).clamp(0, .4),
        child: _match(matches[index], context.text),
      ),
    );
  }

  /// A match with details is a button; an older one only a row.
  Widget _match(MatchRecord match, AppText words) {
    final row = _row(match, words);
    if (!match.hasDetails) return row;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.select();
          onOpen(match);
        },
        child: row,
      ),
    );
  }

  /// A match as a small board: the outcome and the rival's crest stick out
  /// of an ink bar, the score in outlined numbers.
  Widget _row(MatchRecord match, AppText words) {
    return SizedBox(
      height: 74,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 20,
            right: 0,
            top: 12,
            height: 50,
            child: ColoredBox(color: FbdColors.ink),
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
                    OutlinedNumber(
                      '${match.goals}–${match.conceded}',
                      size: 28,
                      outline: 7,
                    ),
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
