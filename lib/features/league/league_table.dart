import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/pages.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/league.dart';
import '../social/friends_model.dart';

/// The members by their points. The button at the end of a row makes its
/// player a friend.
class LeagueTable extends StatelessWidget {
  const LeagueTable({super.key, required this.league, this.friends});

  static const _row = 64.0, _button = 46.0, _number = 28.0, _gap = 6.0;

  /// The bar of my own club.
  static const _mine = Color(0xFF1D4666);

  final League league;
  final FriendsModel? friends;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: _button + 10 + _gap),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: _gap,
            children: [
              for (final label in [
                text.playedShort,
                text.differenceShort,
                text.pointsShort,
              ])
                SizedBox(
                  width: _number,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: FbdText.labelS.copyWith(color: FbdColors.ink),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: FbdPages(
            itemCount: league.table.length,
            itemHeight: _row,
            spacing: 6,
            initialItem: league.table.indexWhere((m) => m.uid == league.me),
            itemBuilder: (context, i) => _member(context, i, league.table[i]),
          ),
        ),
      ],
    );
  }

  Widget _member(BuildContext context, int i, LeagueMember member) {
    final isMe = member.uid == league.me;
    final colour = isMe ? _mine : FbdColors.ink;
    Widget number(String number, {bool isBig = false}) => SizedBox(
      width: _number,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: PlainNumber(
          number,
          size: isBig ? 26 : 17,
          color: isBig ? FbdColors.tierGold : FbdColors.paper,
        ),
      ),
    );
    final difference = member.difference;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 18,
          right: 0,
          top: 8,
          height: 48,
          child: CustomPaint(painter: SlabPainter(colour, lip: 5)),
        ),
        Positioned(
          left: 0,
          top: 10,
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: switch (i) {
                0 => FbdColors.tierGold,
                1 => FbdColors.tierSilver,
                2 => FbdColors.tierBronze,
                _ => FbdColors.textSecondary,
              },
              shape: BoxShape.circle,
              border: Border.all(color: colour, width: 4),
            ),
            child: OutlinedNumber('${i + 1}', size: 20, outline: 5),
          ),
        ),
        Positioned(
          left: 48,
          top: 5,
          child: Halo(
            color: colour,
            width: 4,
            edge: 2,
            child: SizedBox(
              height: 52,
              width: 52 * ClubCrest.aspectRatio,
              child: ClubCrest(member.club, hasEdge: true),
            ),
          ),
        ),
        Positioned(
          left: 104,
          right: 10,
          top: 8,
          height: 43,
          child: Row(
            spacing: _gap,
            children: [
              Expanded(
                child: Text(
                  nameUpperCase(member.club.name),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FbdText.titleM.copyWith(
                    fontSize: 14,
                    height: 1.15,
                    color: FbdColors.paper,
                  ),
                ),
              ),
              number('${member.played}'),
              number(difference > 0 ? '+$difference' : '$difference'),
              number('${member.points}', isBig: true),
              const SizedBox(width: _button),
            ],
          ),
        ),
        if (friends case final friends? when friends.isFriend(member.uid))
          const Positioned(
            right: 16,
            top: 17,
            child: FbdIcon('friends', size: 26, color: FbdColors.disabledText),
          )
        else if (friends case final friends? when !isMe)
          Positioned(
            right: 6,
            top: 4,
            width: _button,
            height: 50,
            child: Semantics(
              container: true,
              button: true,
              label: '${context.text.addFriend}, ${member.club.name}',
              excludeSemantics: true,
              child: Pressable(
                onTap: () {
                  Haptics.medium();
                  friends.addPlayer(member.uid);
                },
                builder: (context, isDown) => Slab(
                  color: FbdColors.glowMine,
                  isDown: isDown,
                  child: const Center(
                    child: FbdIcon(
                      'friend_add',
                      size: 28,
                      color: FbdColors.paper,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
