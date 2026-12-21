import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/keeper.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';
import 'play_ticket.dart';

/// S3 · the club, the keeper and the ticket into the next match.
class PlayTab extends StatelessWidget {
  const PlayTab({
    super.key,
    required this.store,
    required this.onPlay,
    required this.onPractice,
    required this.onFriend,
    required this.onClub,
    required this.onSettings,
  });

  final GameStore store;
  final Future<void> Function() onPlay;

  /// A match against the bot straight away.
  final Future<void> Function() onPractice;

  /// Null while playing online is not set up.
  final VoidCallback? onFriend;
  final VoidCallback onClub;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  StageSlide(
                    from: AxisDirection.up,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Transform.translate(
                        offset: const Offset(12, 0),
                        child: FbdIconButton(
                          'settings',
                          label: context.text.settings,
                          onPressed: onSettings,
                        ),
                      ),
                    ),
                  ),
                  StageSlide(
                    from: AxisDirection.left,
                    child: _club(context.text),
                  ),
                  StageSlide(
                    from: AxisDirection.right,
                    delay: .08,
                    child: _keeper(context.text),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  StageSlide(
                    from: AxisDirection.down,
                    delay: .1,
                    child: PlayTicket(
                      number: store.matches.length + 1,
                      onTorn: onPlay,
                    ),
                  ),
                  StageSlide(
                    from: AxisDirection.down,
                    delay: .2,
                    child: Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: FbdButton(
                            context.text.playFriend,
                            style: FbdButtonStyle.tertiary,
                            onPressed: onFriend,
                          ),
                        ),
                        Expanded(
                          child: FbdButton(
                            context.text.practice,
                            style: FbdButtonStyle.tertiary,
                            onPressed: onPractice,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// The club as on the match board: an ink bar the crest grows out of,
  /// with the name and the record in outlined numbers.
  Widget _club(AppText text) {
    final club = store.club!;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onClub,
        child: SizedBox(
          height: 96,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(
                left: 30,
                right: 0,
                top: 16,
                height: 64,
                child: ColoredBox(color: FbdColors.ink),
              ),
              Positioned(
                left: 2,
                top: 6,
                child: Halo(
                  color: FbdColors.ink,
                  child: SizedBox(
                    width: 72,
                    height: 84,
                    child: ClubCrest(club, hasEdge: true),
                  ),
                ),
              ),
              Positioned(
                left: 92,
                right: 14,
                top: 16,
                height: 64,
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          nameUpperCase(club.name),
                          style: outlined(
                            FbdText.titleM.copyWith(
                              fontSize: 22,
                              color: FbdColors.paper,
                            ),
                            width: 5,
                          ),
                        ),
                      ),
                    ),
                    _record(store.count(Outcome.win), text.wonShort),
                    _record(store.count(Outcome.draw), text.drawnShort),
                    _record(store.count(Outcome.loss), text.lostShort),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _record(int count, String label) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      OutlinedNumber('$count', size: 26, outline: 7),
      Text(
        label,
        style: FbdText.labelS.copyWith(color: FbdColors.disabledText),
      ),
    ],
  );

  Widget _keeper(AppText text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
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
                    text.boost(id, KeeperBoost.byId(id).name.toUpperCase()),
                    style: outlined(
                      FbdText.titleM.copyWith(
                        fontSize: 15,
                        color: FbdColors.paper,
                      ),
                      width: 4,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
