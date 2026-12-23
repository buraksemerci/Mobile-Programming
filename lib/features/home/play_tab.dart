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
import '../../app/widgets/slab.dart';
import '../../services/game_store.dart';
import '../keeper/keeper_hero.dart';
import '../pack/pack_view.dart';
import '../social/friend_list.dart';
import '../social/friends_model.dart';

import 'play_ticket.dart';

/// T2 · the club, its packs and the ticket into the next match.
class PlayTab extends StatelessWidget {
  const PlayTab({
    super.key,
    required this.store,
    required this.onPlay,
    required this.onPractice,
    required this.onFriend,
    this.onPenalties,
    required this.onClub,
    required this.onKeeper,
    required this.onSettings,
    this.onSocial,
    this.friends,
    this.slotKeys = const [],
    this.hiddenPack,
    this.onPack,
  });

  final GameStore store;
  final Future<void> Function() onPlay;

  /// A match against the bot straight away.
  final Future<void> Function() onPractice;

  /// Null while playing online is not set up.
  final VoidCallback? onFriend;

  /// Only the shoot-out.
  final Future<void> Function()? onPenalties;
  final VoidCallback onClub;
  final VoidCallback onKeeper;
  final VoidCallback onSettings;

  /// Opens the friends; null while playing online is not set up.
  final VoidCallback? onSocial;
  final FriendsModel? friends;

  /// Where the packs lie.
  final List<GlobalKey> slotKeys;

  /// The pack that is on its way.
  final int? hiddenPack;
  final ValueChanged<int>? onPack;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Nothing scrolls: what the rest leaves is for the keeper.
      final ticket = (constraints.maxHeight * .178).clamp(92.0, 132.0);
      final hero = (constraints.maxHeight - ticket - 322).clamp(120.0, 330.0);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StageSlide(
              from: AxisDirection.left,
              child: Row(
                children: [
                  Expanded(child: _club(context.text)),
                  if (onSocial case final onSocial?) ...[
                    const SizedBox(width: 12),
                    _SocialButton(onPressed: onSocial, friends: friends),
                  ],
                  Transform.translate(
                    offset: const Offset(10, 0),
                    child: FbdIconButton(
                      'settings',
                      label: context.text.settings,
                      onPressed: onSettings,
                    ),
                  ),
                ],
              ),
            ),
            StageSlide(
              from: AxisDirection.right,
              delay: .08,
              child: KeeperHero(store: store, height: hero, onTap: onKeeper),
            ),
            StageSlide(
              from: AxisDirection.left,
              delay: .12,
              child: PlayTicket(
                number: store.matches.length + 1,
                height: ticket,
                onTorn: onPlay,
              ),
            ),
            StageSlide(
              from: AxisDirection.right,
              delay: .16,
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
                  if (onPenalties case final onPenalties?)
                    _PenaltyButton(onPressed: onPenalties),
                ],
              ),
            ),
            if (store.keeper != null && slotKeys.isNotEmpty)
              StageSlide(
                from: AxisDirection.down,
                delay: .2,
                child: PackSlots(
                  packs: store.packs,
                  keys: slotKeys,
                  hidden: hiddenPack,
                  onOpen: onPack,
                ),
              ),
          ],
        ),
      );
    },
  );

  /// The club as on the match board: an ink bar the crest grows out of,
  /// with the name.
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
                height: 68,
                child: CustomPaint(painter: SlabPainter(FbdColors.ink, lip: 5)),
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
                          style: FbdText.titleM.copyWith(
                            fontSize: 22,
                            color: FbdColors.paper,
                          ),
                        ),
                      ),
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
}

/// The way to the friends: a blue block with two players growing out of it
/// and how many of them are here.
class _SocialButton extends StatelessWidget {
  const _SocialButton({required this.onPressed, required this.friends});

  final VoidCallback onPressed;
  final FriendsModel? friends;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.text.friends,
    excludeSemantics: true,
    child: Pressable(
      onTap: () {
        Haptics.select();
        onPressed();
      },
      builder: (context, isDown) => SizedBox(
        width: 72,
        height: 68,
        child: Slab(
          color: FbdColors.glowMine,
          isDown: isDown,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(
                left: 8,
                top: -12,
                child: Halo(
                  color: FbdColors.glowMine,
                  child: FbdIcon('friends', size: 56, color: FbdColors.paper),
                ),
              ),
              Positioned(
                left: 0,
                right: 6,
                bottom: 3,
                child: ListenableBuilder(
                  listenable: friends ?? Listenable.merge([]),
                  builder: (context, _) {
                    final here =
                        friends?.friends.where((f) => f.isOnline).length ?? 0;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 4,
                      children: [
                        if (here > 0) ...[
                          const OnlineDot(),
                          PlainNumber('$here', size: 15),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The way to the penalties: a red block that the goal grows out of.
class _PenaltyButton extends StatelessWidget {
  const _PenaltyButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.text.penalties,
    child: Pressable(
      onTap: () {
        Haptics.select();
        onPressed();
      },
      builder: (context, isDown) => SizedBox(
        width: 64,
        height: 56,
        child: Slab(
          color: FbdColors.accent,
          isDown: isDown,
          child: const Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 7,
                top: -6,
                child: Halo(
                  color: FbdColors.accent,
                  child: FbdIcon('spot', size: 50, color: FbdColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
