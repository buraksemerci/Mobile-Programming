import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../core/models/match_record.dart';
import '../../core/models/player_card.dart';
import '../../services/game_store.dart';
import '../keeper/boost_screen.dart';
import '../match/result_screen.dart';
import 'club_tab.dart';
import 'matches_tab.dart';
import 'play_tab.dart';
import 'rules_tab.dart';

enum HomeTab { play, club, matches, rules }

/// The main menu: four tabs over a bottom bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.onPlay,
    required this.onPractice,
    required this.onFriend,
    required this.onSettings,
    this.players = const [],
  });

  final GameStore store;

  /// Every card of the game, for the names in past matches.
  final List<PlayerCard> players;

  /// Opens a match; completes when the player is back.
  final Future<void> Function() onPlay;

  /// Opens a match against the bot straight away.
  final Future<void> Function() onPractice;

  /// Opens playing with a friend; completes when the player is back. Null
  /// while playing online is not set up.
  final Future<void> Function()? onFriend;
  final Future<void> Function() onSettings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeTab _tab = HomeTab.play;
  final _stage = GlobalKey<StageState>();

  /// The open tab's own stage: a new one for every tab, so its parts come in.
  var _tabStage = GlobalKey<StageState>();
  bool _isSwitching = false;

  /// The tab the bar shows as open: the new one at once, while the old one
  /// is still leaving.
  HomeTab _chosen = HomeTab.play;

  /// The menu goes to the edges before [open] and comes back after it.
  Future<void> _away(Future<void> Function() open) async {
    final stage = _stage.currentState, tab = _tabStage.currentState;
    await Future.wait([?stage?.leave(), ?tab?.leave()]);
    await open();
    if (mounted) await Future.wait([?stage?.come(), ?tab?.come()]);
  }

  /// The open tab's parts go to their edges, then the new tab's come in.
  Future<void> _open(HomeTab tab) async {
    if (tab == _tab || _isSwitching) return;
    Haptics.select();
    _isSwitching = true;
    setState(() => _chosen = tab);
    await _tabStage.currentState?.leave();
    if (!mounted) return;
    setState(() {
      _tab = tab;
      _tabStage = GlobalKey<StageState>();
      _isSwitching = false;
    });
  }

  /// A past match, on the screen it ended with.
  Future<void> _openMatch(MatchRecord match) {
    final me = match.mySide!;
    return _away(
      () => Navigator.push(
        context,
        StageRoute<void>(
          (context) => ResultScreen(
            clubs: {me: widget.store.club!, me.other: match.opponent},
            me: me,
            result: match.result!,
            players: {for (final card in widget.players) card.id: card},
            onAgain: null,
            onHome: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: Stage(
      key: _stage,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Stage(
                key: _tabStage,
                child: ListenableBuilder(
                  listenable: widget.store,
                  builder: (context, _) => switch (_tab) {
                    HomeTab.play => PlayTab(
                      store: widget.store,
                      onPlay: () => _away(widget.onPlay),
                      onPractice: () => _away(widget.onPractice),
                      onFriend: switch (widget.onFriend) {
                        null => null,
                        final onFriend => () => _away(onFriend),
                      },
                      onClub: () => _open(HomeTab.club),
                      onKeeper: () => _away(
                        () => Navigator.push(
                          context,
                          StageRoute<void>(
                            (context) => BoostScreen(store: widget.store),
                          ),
                        ),
                      ),
                      onSettings: () => _away(widget.onSettings),
                    ),
                    HomeTab.club => ClubTab(store: widget.store),
                    HomeTab.matches => MatchesTab(
                      store: widget.store,
                      onOpen: _openMatch,
                    ),
                    HomeTab.rules => const RulesTab(),
                  },
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: StageSlide(
          from: AxisDirection.down,
          child: _bar(context),
        ),
      ),
    ),
  );

  /// An ink bar; the open tab's icon grows out of it.
  Widget _bar(BuildContext context) => ColoredBox(
    color: FbdColors.ink,
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        height: 60,
        child: Row(
          children: [
            for (final tab in HomeTab.values)
              Expanded(child: _item(context, tab)),
          ],
        ),
      ),
    ),
  );

  Widget _item(BuildContext context, HomeTab tab) {
    final isActive = tab == _chosen;
    final label = switch (tab) {
      HomeTab.play => context.text.tabPlay,
      HomeTab.club => context.text.tabClub,
      HomeTab.matches => context.text.tabMatches,
      HomeTab.rules => context.text.tabRules,
    };
    return Semantics(
      button: true,
      selected: isActive,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(tab),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              top: isActive ? -20 : 10,
              child: AnimatedScale(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                scale: isActive ? 1 : .6,
                child: isActive
                    ? Halo(
                        color: FbdColors.ink,
                        width: 6,
                        edge: 0,
                        child: FbdIcon(
                          tab.name,
                          size: 40,
                          color: FbdColors.paper,
                        ),
                      )
                    : FbdIcon(
                        tab.name,
                        size: 40,
                        color: FbdColors.disabledText,
                      ),
              ),
            ),
            Positioned(
              bottom: 6,
              child: Text(
                label,
                style: FbdText.labelS.copyWith(
                  color: isActive ? FbdColors.paper : FbdColors.disabledText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
