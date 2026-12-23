import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/pack.dart';
import '../../core/models/player_card.dart';
import '../../services/game_store.dart';
import '../keeper/keeper_tab.dart';
import '../league/league_model.dart';
import '../league/league_tab.dart';
import '../pack/guide.dart';
import '../pack/pack_screen.dart';
import '../pack/pack_view.dart';
import '../social/friends_model.dart';
import '../story/story_words.dart';
import 'club_screen.dart';
import 'play_tab.dart';

/// The one the app opens with stands in the middle.
enum HomeTab { keeper, play, league }

/// The main menu: three tabs over a bottom bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.onPlay,
    required this.onPractice,
    this.onPenalties,
    required this.onFriend,
    required this.onSettings,
    this.players = const [],
    this.gift,
    this.league,
    this.friends,
    this.onSocial,
  });

  /// Null while playing online is not set up.
  final LeagueModel? league;
  final FriendsModel? friends;

  /// Opens the friends; completes when the player is back.
  final Future<void> Function()? onSocial;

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
  final Future<void> Function()? onPenalties;

  /// Opens playing with a friend; completes when the player is back. Null
  /// while playing online is not set up.
  final Future<void> Function()? onFriend;
  final Future<void> Function() onSettings;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

/// What the first pack teaches, one thing after the other.
enum _Lesson { open, keeper, upgrade, equip, play }

class HomeScreenState extends State<HomeScreen>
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
  final _tabKeys = {for (final tab in HomeTab.values) tab: GlobalKey()};
  final _boostKey = GlobalKey();

  /// The boost of the first pack, until it is in its slot.
  KeeperBoost? _taught;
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
    await _teach(_Lesson.open, wait);
  }

  /// Lights the next thing once what the last one did has been seen.
  Future<void> _teach(_Lesson lesson, Duration wait) async {
    if (_lesson != null) setState(() => _lesson = null);
    await Future<void>.delayed(wait + const Duration(milliseconds: 150));
    if (mounted) setState(() => _lesson = lesson);
  }

  Future<void> _openPack(int slot) async {
    final from = placeOnScreen(_slotKeys[slot]);
    final to = placeOnScreen(_tabKeys[HomeTab.keeper]!);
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
    _taught = KeeperBoost.byId(pack.boostId);
    await _teach(_Lesson.keeper, const Duration(milliseconds: 450));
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
    await _isBack();
    if (mounted) await Future.wait([?stage?.come(), ?tab?.come()]);
  }

  Completer<void>? _back;

  /// A match comes in over whatever is open.
  bool _isEntering = false;

  /// Closes what is open over the menu and opens [match], once the menu has
  /// gone to its edges.
  Future<void> enter(Route<void> match) async {
    final navigator = Navigator.of(context);
    _isEntering = true;
    navigator.popUntil((route) => route.isFirst);
    await _away(() {
      _isEntering = false;
      return navigator.push(match);
    });
  }

  /// A route that was replaced by the next, as by a rematch, is done before
  /// the player is back here.
  Future<void> _isBack() {
    if (!mounted || _isHere) return Future.value();
    return (_back ??= Completer<void>()).future;
  }

  bool get _isHere =>
      !_isEntering && (ModalRoute.of(context)?.isCurrent ?? true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isHere) return;
    _back?.complete();
    _back = null;
  }

  Future<void> _openClub() => Navigator.push(
    context,
    StageRoute<void>(
      (context) => ClubScreen(store: widget.store, players: widget.players),
    ),
  );

  /// The open tab's parts go to their edges, then the new tab's come in.
  Future<void> _open(HomeTab tab) async {
    if (tab == _tab || _isSwitching) return;
    Haptics.select();
    _isSwitching = true;
    setState(() {
      _chosen = tab;
      _lesson = null;
    });
    await _tabStage.currentState?.leave();
    if (!mounted) return;
    setState(() {
      _tab = tab;
      _tabStage = GlobalKey<StageState>();
      _isSwitching = false;
    });
    if (_taught case final boost? when tab == HomeTab.keeper) {
      await _teach(
        widget.store.canUpgrade(boost) ? _Lesson.upgrade : _Lesson.equip,
        Stage.duration,
      );
    }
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
            target: switch (lesson) {
              _Lesson.open => _slotKeys.first,
              _Lesson.keeper => _tabKeys[HomeTab.keeper]!,
              _Lesson.upgrade || _Lesson.equip => _boostKey,
              _Lesson.play => _tabKeys[HomeTab.play]!,
            },
            text: switch (lesson) {
              _Lesson.open => StoryWords.of(context).openGift,
              _Lesson.keeper => StoryWords.of(context).improve,
              _Lesson.upgrade => StoryWords.of(context).upgrade,
              _Lesson.equip => StoryWords.of(context).equip,
              _Lesson.play => StoryWords.of(context).ready,
            },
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
                    HomeTab.keeper => KeeperTab(
                      store: widget.store,
                      lesson: _taught,
                      lessonKey: _boostKey,
                      onUpgraded: () {
                        if (_lesson != _Lesson.upgrade) return;
                        _teach(
                          _Lesson.equip,
                          const Duration(milliseconds: 700),
                        );
                      },
                      onChosen: () {
                        if (_lesson != _Lesson.equip) return;
                        _taught = null;
                        _teach(_Lesson.play, const Duration(milliseconds: 400));
                      },
                    ),
                    HomeTab.play => PlayTab(
                      store: widget.store,
                      onPlay: () => _away(widget.onPlay),
                      onPractice: () => _away(widget.onPractice),
                      onPenalties: switch (widget.onPenalties) {
                        null => null,
                        final onPenalties => () => _away(onPenalties),
                      },
                      onFriend: switch (widget.onFriend) {
                        null => null,
                        final onFriend => () => _away(onFriend),
                      },
                      onClub: () => _away(_openClub),
                      onKeeper: () => _open(HomeTab.keeper),
                      slotKeys: _slotKeys,
                      hiddenPack: _hiddenPack,
                      onPack: _openPack,
                      onSettings: () => _away(widget.onSettings),
                      friends: widget.friends,
                      onSocial: switch (widget.onSocial) {
                        null => null,
                        final onSocial => () => _away(onSocial),
                      },
                    ),
                    HomeTab.league => LeagueTab(
                      model: widget.league,
                      open: (route) =>
                          _away(() => Navigator.push(context, route)),
                      friends: widget.friends,
                    ),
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
  Widget _bar(BuildContext context) => CustomPaint(
    painter: const SlabPainter(FbdColors.ink, lip: 0),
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
      HomeTab.keeper => context.text.tabKeeper,
      HomeTab.play => context.text.tabPlay,
      HomeTab.league => context.text.tabLeague,
    };
    final icon = tab == HomeTab.keeper ? 'glove' : tab.name;
    return Semantics(
      key: _tabKeys[tab],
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
                        child: FbdIcon(icon, size: 40, color: FbdColors.paper),
                      )
                    : FbdIcon(icon, size: 40, color: FbdColors.disabledText),
              ),
            ),
            if (tab == HomeTab.keeper)
              Positioned(
                top: -8,
                left: 0,
                right: 0,
                child: ListenableBuilder(
                  listenable: widget.store,
                  builder: (context, _) =>
                      !isActive && keeperBoosts.any(widget.store.canUpgrade)
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.only(left: 40),
                            child: NewBadge(size: 26),
                          ),
                        )
                      : const SizedBox(),
                ),
              ),
            if (widget.league case final league? when tab == HomeTab.league)
              Positioned(
                top: -8,
                left: 0,
                right: 0,
                child: ListenableBuilder(
                  listenable: league,
                  builder: (context, _) => !isActive && league.hasNews
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.only(left: 40),
                            child: NewBadge(size: 26),
                          ),
                        )
                      : const SizedBox(),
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
