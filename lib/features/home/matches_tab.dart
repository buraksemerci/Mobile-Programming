import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';

/// T2 · past matches, newest first.
class MatchesTab extends StatelessWidget {
  const MatchesTab({super.key, required this.store});

  final GameStore store;

  @override
  Widget build(BuildContext context) {
    final matches = store.matches;
    if (matches.isEmpty) {
      return Center(
        child: Text(
          'NO MATCHES YET',
          style: FbdText.titleM.copyWith(color: FbdColors.textSecondary),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      itemCount: matches.length,
      separatorBuilder: (context, _) =>
          const Divider(height: 1, color: FbdColors.disabledFill),
      itemBuilder: (context, index) => _row(matches[index]),
    );
  }

  Widget _row(MatchRecord match) {
    final (letter, fill, text) = switch (match.outcome) {
      Outcome.win => ('W', FbdColors.ink, FbdColors.paper),
      Outcome.draw => ('D', FbdColors.raised, FbdColors.ink),
      Outcome.loss => ('L', FbdColors.accent, FbdColors.paper),
    };
    final hasPenalties = match.outcome == Outcome.draw;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              border: Border.all(color: FbdColors.ink, width: 2),
            ),
            child: Text(letter, style: FbdText.titleM.copyWith(color: text)),
          ),
          SizedBox(height: 44, child: ClubCrest(match.opponent)),
          Expanded(
            child: Text(
              match.opponent.name,
              style: FbdText.bodyM.copyWith(color: FbdColors.ink),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${match.goals} – ${match.conceded}',
                style: FbdText.titleM.copyWith(color: FbdColors.ink),
              ),
              if (hasPenalties)
                Text(
                  'PEN ${match.penalties}–${match.penaltiesConceded}',
                  style: FbdText.labelS.copyWith(color: FbdColors.accent),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
