import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/score_board.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';
import '../keeper/keeper_panel.dart';
import '../pack/pack_view.dart';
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
    required this.onKeeper,
    required this.onSettings,
    this.slotKeys = const [],
    this.keeperKey,
    this.hiddenPack,
    this.onPack,
  });

  final GameStore store;
  final Future<void> Function() onPlay;

  /// A match against the bot straight away.
  final Future<void> Function() onPractice;

  /// Null while playing online is not set up.
  final VoidCallback? onFriend;
  final VoidCallback onClub;
  final VoidCallback onKeeper;
  final VoidCallback onSettings;

  /// Where the packs lie and where their cards go.
  final List<GlobalKey> slotKeys;
  final GlobalKey? keeperKey;

  /// The pack that is on its way.
  final int? hiddenPack;
  final ValueChanged<int>? onPack;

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
                    child: _keeper(),
                  ),
                  if (store.keeper != null && slotKeys.isNotEmpty)
                    StageSlide(
                      from: AxisDirection.left,
                      delay: .16,
                      child: PackSlots(
                        packs: store.packs,
                        keys: slotKeys,
                        hidden: hiddenPack,
                        onOpen: onPack,
                      ),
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

  Widget _keeper() => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.select();
        onKeeper();
      },
      child: Stack(
        key: keeperKey,
        clipBehavior: Clip.none,
        children: [
          KeeperPanel(
            club: store.club!,
            boostIds: store.boostIds,
            look: store.keeper,
            levels: store.boostLevels,
          ),
          if (keeperBoosts.any(store.canUpgrade))
            const Positioned(right: -10, top: -10, child: NewBadge()),
        ],
      ),
    ),
  );
}
