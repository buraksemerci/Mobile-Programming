import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/keeper.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';
import 'paper_card.dart';
import 'play_ticket.dart';

/// S3 · the club, the keeper and the ticket into the next match.
class PlayTab extends StatelessWidget {
  const PlayTab({
    super.key,
    required this.store,
    required this.onPlay,
    required this.onFriend,
    required this.onClub,
  });

  final GameStore store;
  final Future<void> Function() onPlay;

  /// Null while playing online is not set up.
  final VoidCallback? onFriend;
  final VoidCallback onClub;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [_club(), _keeper()],
              ),
              const SizedBox(height: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  PlayTicket(number: store.matches.length + 1, onTorn: onPlay),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: FbdButton(
                          'Play a friend',
                          style: FbdButtonStyle.tertiary,
                          onPressed: onFriend,
                        ),
                      ),
                      Expanded(
                        child: FbdButton(
                          'Practice vs bot',
                          style: FbdButtonStyle.tertiary,
                          onPressed: onPlay,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _club() {
    final club = store.club!;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onClub,
        child: PaperCard(
          child: Row(
            spacing: 14,
            children: [
              SizedBox(height: 70, child: ClubCrest(club)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        nameUpperCase(club.name),
                        style: FbdText.titleM.copyWith(color: FbdColors.ink),
                      ),
                    ),
                    Row(
                      spacing: 12,
                      children: [
                        _record(store.count(Outcome.win), 'W'),
                        _record(store.count(Outcome.draw), 'D'),
                        _record(store.count(Outcome.loss), 'L'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _record(int count, String label) => Row(
    spacing: 4,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Text(
        '$count',
        style: FbdText.titleM.copyWith(fontSize: 18, color: FbdColors.ink),
      ),
      Text(
        label,
        style: FbdText.labelS.copyWith(color: FbdColors.textSecondary),
      ),
    ],
  );

  Widget _keeper() => PaperCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Container(
          width: 128,
          decoration: BoxDecoration(
            border: Border.all(color: FbdColors.ink, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRect(
                child: Container(
                  height: 80,
                  color: FbdColors.tierSilver,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: double.infinity,
                    child: KeeperPortrait(kit: Kit.of(store.club!), width: 120),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  spacing: 6,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${Keeper.overall}',
                      style: FbdText.titleL.copyWith(
                        fontSize: 28,
                        color: FbdColors.ink,
                      ),
                    ),
                    Text(
                      'GK',
                      style: FbdText.titleM.copyWith(
                        fontSize: 15,
                        color: FbdColors.accent,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                color: FbdColors.ink,
                padding: const EdgeInsets.all(8),
                child: Text(
                  nameUpperCase(Keeper.name),
                  style: FbdText.titleM.copyWith(
                    fontSize: 15,
                    color: FbdColors.paper,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            spacing: 6,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final id in store.boostIds)
                Container(
                  height: 48,
                  color: FbdColors.ink,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    KeeperBoost.byId(id).name.toUpperCase(),
                    style: FbdText.labelM.copyWith(color: FbdColors.paper),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
