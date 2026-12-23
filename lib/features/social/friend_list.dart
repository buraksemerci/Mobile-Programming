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
import '../../core/models/friend.dart';
import 'friends_model.dart';

/// Has the game open right now.
class OnlineDot extends StatelessWidget {
  const OnlineDot({super.key, this.isOnline = true});

  final bool isOnline;

  @override
  Widget build(BuildContext context) => Container(
    width: 12,
    height: 12,
    decoration: BoxDecoration(
      color: isOnline ? const Color(0xFF4FB477) : FbdColors.textSecondary,
      shape: BoxShape.circle,
      border: Border.all(color: FbdColors.paper, width: 2),
    ),
  );
}

/// The friends on pages; the whistle of a row asks for a match and takes it
/// back. A tap on the row shows the way to remove the friend, where that is
/// allowed.
class FriendList extends StatefulWidget {
  const FriendList({
    super.key,
    required this.friends,
    this.isFinal = false,
    this.canRemove = false,
  });

  static const row = 62.0, gap = 6.0;

  final FriendsModel friends;

  /// Whether the match has to have a winner.
  final bool isFinal, canRemove;

  @override
  State<FriendList> createState() => _FriendListState();
}

class _FriendListState extends State<FriendList> {
  /// The friend who may be removed.
  String? _open;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.friends, widget.friends.caller]),
    builder: (context, _) {
      final friends = widget.friends.friends;
      if (friends.isEmpty) return const SizedBox();
      return FbdPages(
        itemCount: friends.length,
        itemHeight: FriendList.row,
        spacing: FriendList.gap,
        itemBuilder: (context, i) => _row(context.text, friends[i]),
      );
    },
  );

  Widget _row(AppText text, Friend friend) {
    final isCalling = widget.friends.caller.calling == friend.uid;
    final isOpen = widget.canRemove && _open == friend.uid;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.canRemove
          ? () => setState(() => _open = isOpen ? null : friend.uid)
          : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 18,
            right: 0,
            top: 7,
            height: 48,
            child: CustomPaint(painter: SlabPainter(FbdColors.ink, lip: 5)),
          ),
          Positioned(
            left: 4,
            top: 2,
            child: Halo(
              color: FbdColors.ink,
              width: 4,
              edge: 2,
              child: SizedBox(
                height: 56,
                width: 56 * ClubCrest.aspectRatio,
                child: ClubCrest(friend.club, hasEdge: true),
              ),
            ),
          ),
          Positioned(
            left: 64,
            right: 8,
            top: 7,
            height: 43,
            child: Row(
              spacing: 10,
              children: [
                OnlineDot(isOnline: friend.isOnline),
                Expanded(
                  child: Text(
                    nameUpperCase(friend.club.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FbdText.titleM.copyWith(
                      fontSize: 17,
                      color: FbdColors.paper,
                    ),
                  ),
                ),
                if (isOpen)
                  _button(
                    '${text.removeFriend}, ${friend.club.name}',
                    FbdColors.accent,
                    PlainNumber(nameUpperCase(text.removeFriend), size: 17),
                    () => widget.friends.remove(friend.uid),
                  )
                else
                  _button(
                    isCalling
                        ? text.callBack
                        : '${text.askMatch}, ${friend.club.name}',
                    isCalling ? FbdColors.tierGold : FbdColors.accent,
                    isCalling
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 3.5,
                              color: FbdColors.ink,
                            ),
                          )
                        : const FbdIcon(
                            'whistle',
                            size: 30,
                            color: FbdColors.paper,
                          ),
                    () => widget.friends.toggleInvite(
                      friend,
                      isFinal: widget.isFinal,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(String label, Color color, Widget child, VoidCallback onTap) =>
      Semantics(
        container: true,
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          onTap: () {
            Haptics.medium();
            onTap();
          },
          builder: (context, isDown) => SizedBox(
            width: 54,
            height: 48,
            child: Slab(
              color: color,
              isDown: isDown,
              child: Center(child: child),
            ),
          ),
        ),
      );
}
