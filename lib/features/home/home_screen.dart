import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/match_record.dart';
import '../../core/models/pack.dart';
import '../../core/models/player_card.dart';
import '../../services/game_store.dart';
import '../keeper/boost_screen.dart';
import '../match/result_screen.dart';
import '../pack/guide.dart';
import '../pack/pack_screen.dart';
import '../pack/pack_view.dart';
import '../story/story_words.dart';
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
    this.gift,
  });

  final GameStore store;

  /// Set to where the last pack of the store lay on the result screen; it
  /// slides from there to its place.
  final ValueNotifier<Rect?>? gift;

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

/// What the first pack teaches on this screen.
enum _Lesson { open, keeper }

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  HomeTab _tab = HomeTab.play;
  final _stage = GlobalKey<StageState>();

  /// The open tab's own stage: a new one for every tab, so its parts come in.
  var _tabStage = GlobalKey<StageState>();
  bool _isSwitching = false;

  /// The tab the bar shows as open: the new one at once, while the old one
  /// is still leaving.
  HomeTab _chosen = HomeTab.play;

  final _slotKeys = List.generate(Pack.slots, (_) => GlobalKey());
  final _keeperKey = GlobalKey();
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );
  int? _hiddenPack;
  Rect? _giftFrom;
  _Lesson? _lesson;

  @override
  void initState() {
    super.initState();
    widget.gift?.addListener(_land);
    _land(isBuilt: false);
    // Closed before its first pack was opened.
    if (_hiddenPack == null) _teachOpening(Stage.duration);
  }

  @override
  void dispose() {
    widget.gift?.removeListener(_land);
    _flight.dispose();
    super.dispose();
  }

  /// The gift slides to its place once the menu has come in.
  Future<void> _land({bool isBuilt = true}) async {
    final from = widget.gift?.value;
    if (from == null || widget.store.packs.isEmpty) return;
    widget.gift!.value = null;
    void hide() {
      _giftFrom = from;
      _hiddenPack = widget.store.packs.length - 1;
    }

    isBuilt ? setState(hide) : hide();
    await _flight.forward(from: 0).orCancel.catchError((_) {});
    if (!mounted) return;
    Haptics.heavy();
    setState(() {
      _hiddenPack = null;
      _giftFrom = null;
    });
    unawaited(_teachOpening(const Duration(milliseconds: 200)));
  }

  Future<void> _teachOpening(Duration wait) async {
    if (!widget.store.packs.any((pack) => pack.isFirst)) return;
    await Future<void>.delayed(wait + const Duration(milliseconds: 150));
    if (mounted) setState(() => _lesson = _Lesson.open);
  }

  Future<void> _openPack(int slot) async {
    final from = placeOnScreen(_slotKeys[slot]);
    final to = placeOnScreen(_keeperKey);
    if (from == null || to == null || _hiddenPack != null) return;
    final store = widget.store, pack = store.packs[slot];
    if (!pack.isReady(DateTime.now())) {
      // The first touch starts its clock.
      store.startPack(pack, DateTime.now())
          ? Haptics.medium()
          : Haptics.light();
      return;
    }
    setState(() {
      _lesson = null;
      _hiddenPack = slot;
    });
    await Navigator.push(
      context,
      StageRoute<void>(
        (context) => PackScreen(
          pack: pack,
          keeper: store.keeper!,
          club: store.club!,
          from: PackSlots.packIn(from),
          to: to,
          onDone: () => Navigator.pop(context),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _hiddenPack = null);
    store.openPack(pack);
    if (!pack.isFirst) return;
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mounted) setState(() => _lesson = _Lesson.keeper);
  }

  void _openKeeper() {
    final isLesson = _lesson == _Lesson.keeper;
    if (isLesson) setState(() => _lesson = null);
    _away(
      () => Navigator.push(
        context,
        StageRoute<void>(
          (context) => BoostScreen(
            store: widget.store,
            lesson: isLesson ? KeeperBoost.byId(Pack.first.boostId) : null,
          ),
        ),
      ),
    );
  }

  /// The gift on its way: it waits for the menu, then slides to its place.
  Widget _gift(BuildContext context) => AnimatedBuilder(
    animation: _flight,
    builder: (context, _) {
      final from = _giftFrom!;
      final t = Curves.easeInOutCubic.transform(
        ((_flight.value - .36) / .64).clamp(0.0, 1.0),
      );
      final slot = placeOnScreen(_slotKeys[_hiddenPack!]);
      final place = slot == null ? from : PackSlots.packIn(slot);
      return Stack(
        children: [
          Positioned.fromRect(
            rect: Rect.lerp(from, place, t)!,
            child: Center(
              child: Halo(
                color: FbdColors.ink,
                width: 5 - t,
                edge: 2,
                child: PackView(color: rarityColor(Rarity.common)),
              ),
            ),
          ),
        ],
      );
    },
  );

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
            keeper: widget.store.keeper,
            onHome: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: _menu(context)),
      if (_giftFrom != null)
        Positioned.fill(child: IgnorePointer(child: _gift(context))),
      if (_lesson case final lesson?)
        Positioned.fill(
          key: ValueKey(lesson),
          child: Guide(
            target: lesson == _Lesson.open ? _slotKeys.first : _keeperKey,
            text: lesson == _Lesson.open
                ? StoryWords.of(context).openGift
                : StoryWords.of(context).improve,
          ),
        ),
    ],
  );

  Widget _menu(BuildContext context) => MediaQuery.withClampedTextScaling(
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
                      onKeeper: _openKeeper,
                      slotKeys: _slotKeys,
                      keeperKey: _keeperKey,
                      hiddenPack: _hiddenPack,
                      onPack: _openPack,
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
