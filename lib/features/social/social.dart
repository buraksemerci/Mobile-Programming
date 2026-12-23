import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/club.dart';
import '../../services/friends.dart';
import '../../services/game_store.dart';
import '../../services/leagues.dart';
import '../../services/lobby.dart';
import '../league/league_model.dart';
import 'friends_model.dart';
import 'match_caller.dart';

/// Everything between this player and the others, as long as the app runs.
class Social extends ChangeNotifier {
  Social(GameStore store, Lobby lobby, Leagues leagues, Friends friends)
    : caller = MatchCaller(store, lobby) {
    league = LeagueModel(store, leagues, caller);
    this.friends = FriendsModel(store, friends, caller);
  }

  final MatchCaller caller;
  late final LeagueModel league;
  late final FriendsModel friends;

  Club? _accepted;
  Timer? _away;

  /// Who has just come to my call.
  Club? get accepted => _accepted;

  void showAccepted(Club rival) {
    Haptics.heavy();
    Sounds.play(Sound.notice);
    _accepted = rival;
    notifyListeners();
    _away?.cancel();
    _away = Timer(const Duration(milliseconds: 2400), () {
      _accepted = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _away?.cancel();
    league.dispose();
    friends.dispose();
    caller.dispose();
    super.dispose();
  }
}

/// While [child] is shown the player is in a match.
class Playing extends StatefulWidget {
  const Playing({super.key, required this.caller, required this.child});

  final MatchCaller? caller;
  final Widget child;

  @override
  State<Playing> createState() => _PlayingState();
}

class _PlayingState extends State<Playing> {
  @override
  void initState() {
    super.initState();
    Sounds.enterMatch();
    widget.caller?.enter();
  }

  @override
  void dispose() {
    Sounds.leaveMatch();
    widget.caller?.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// What comes in from the top over every screen: a friend's invitation, or
/// that my own call was answered.
class Notices extends StatelessWidget {
  const Notices(this.social, {super.key});

  final Social social;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: SafeArea(
      minimum: const EdgeInsets.only(top: 12),
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: ListenableBuilder(
              listenable: Listenable.merge([
                social,
                social.friends,
                social.caller,
              ]),
              builder: (context, _) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 340),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => SlideTransition(
                  position: Tween(
                    begin: const Offset(0, -2.6),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
                child: _notice(context.text),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _notice(AppText text) {
    if (social.accepted case final rival?) {
      return NoticeBar(
        key: const ValueKey('accepted'),
        rival: rival,
        words: text.callAccepted,
      );
    }
    final invite = social.caller.isFree ? social.friends.invite : null;
    if (invite == null) return const SizedBox();
    final (friend, asked) = invite;
    return NoticeBar(
      key: ValueKey(asked.room),
      rival: friend.club,
      words: text.wantsMatch,
      onAccept: () => social.friends.accept(asked),
      onDecline: () => social.friends.decline(asked),
    );
  }
}

/// A crest that sticks out of a red bar with what its club wants.
class NoticeBar extends StatelessWidget {
  const NoticeBar({
    super.key,
    required this.rival,
    required this.words,
    this.onAccept,
    this.onDecline,
  });

  final Club rival;
  final String words;

  /// Without them it only tells.
  final VoidCallback? onAccept, onDecline;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return SizedBox(
      height: 78,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 24,
            right: 0,
            top: 5,
            bottom: 5,
            child: CustomPaint(painter: SlabPainter(FbdColors.accent)),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: Halo(
              color: FbdColors.accent,
              child: SizedBox(
                height: 76,
                width: 76 * ClubCrest.aspectRatio,
                child: ClubCrest(rival, hasEdge: true),
              ),
            ),
          ),
          Positioned(
            left: 80,
            right: 10,
            top: 5,
            bottom: 11,
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        PlainNumber(nameUpperCase(rival.name), size: 18),
                        Text(
                          words,
                          style: FbdText.labelM.copyWith(
                            color: FbdColors.paper,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (onDecline case final onDecline?)
                  _button('close', text.decline, FbdColors.ink, onDecline),
                if (onAccept case final onAccept?)
                  _button('check', text.accept, FbdColors.tierGold, onAccept),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(String icon, String label, Color color, VoidCallback onTap) =>
      SizedBox(
        width: 54,
        height: 52,
        child: Semantics(
          container: true,
          button: true,
          label: label,
          excludeSemantics: true,
          child: Pressable(
            onTap: () {
              Haptics.medium();
              onTap();
            },
            builder: (context, isDown) => Slab(
              color: color,
              isDown: isDown,
              child: Center(
                child: FbdIcon(
                  icon,
                  size: 26,
                  color: color == FbdColors.tierGold
                      ? FbdColors.ink
                      : FbdColors.paper,
                ),
              ),
            ),
          ),
        ),
      );
}
