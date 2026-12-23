import 'dart:math';

import 'package:flutter/material.dart';

import '../core/models/club.dart';
import '../core/models/keeper.dart';
import '../core/models/match_record.dart';
import '../core/models/pack.dart';
import '../core/models/player_card.dart';
import '../core/sim/match_result.dart';
import '../core/models/side.dart';
import '../features/home/home_screen.dart';
import '../features/intro/intro_screen.dart';
import '../features/lobby/lobby_screen.dart';
import '../features/match/match_flow.dart';
import '../features/settings/settings_screen.dart';
import '../features/pack/guide.dart';
import '../features/story/story_screen.dart';
import '../features/tutorial/tutorial_screen.dart';
import '../services/bot_match_room.dart';
import '../services/game_store.dart';
import '../services/lobby.dart';
import '../services/match_room.dart';
import '../services/online_match_room.dart';
import 'haptics.dart';
import 'stage.dart';
import 'widgets/table_surface.dart';
import 'text.dart';
import 'theme.dart';

class FootballBlindDraftApp extends StatelessWidget {
  const FootballBlindDraftApp({
    super.key,
    required this.players,
    required this.store,
    this.lobby,
  });

  final List<PlayerCard> players;
  final GameStore store;

  /// Null while playing online is not set up.
  final Lobby? lobby;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, home) {
      Haptics.isOn = store.hasVibration;
      return MaterialApp(
        title: 'Football Blind Draft',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: switch (store.language) {
          null => null,
          final code => Locale(code),
        },
        localizationsDelegates: AppText.localizationsDelegates,
        supportedLocales: AppText.supportedLocales,
        // One paper pitch under every screen; it never moves.
        builder: (context, navigator) => Stack(
          children: [
            const Positioned.fill(child: TableSurface()),
            ?navigator,
          ],
        ),
        home: home,
      );
    },
    child: _Start(players: players, store: store, lobby: lobby),
  );
}

/// What the app opens with: the intro, then the tutorial and the club until
/// both are done, then the main menu.
class _Start extends StatefulWidget {
  const _Start({
    required this.players,
    required this.store,
    required this.lobby,
  });

  final List<PlayerCard> players;
  final GameStore store;
  final Lobby? lobby;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  bool _isIntroDone = false;
  final _giftKey = GlobalKey();

  /// Where a won pack lies as the menu takes over from the result.
  final _gift = ValueNotifier<Rect?>(null);
  MatchResult? _firstMatch;

  /// The story, the first match and the menu hand over without a cut.
  bool _isHandOver = false;

  @override
  void dispose() {
    _gift.dispose();
    super.dispose();
  }

  void _found(KeeperLook keeper, Club club) {
    _isHandOver = true;
    _store.found(keeper, club);
  }

  /// After the first match: it counts, and its pack goes to the menu.
  void _finishFirstMatch() {
    final result = _firstMatch;
    if (result != null) {
      _store.addMatch(
        MatchRecord(
          opponent: botClubs.first,
          goals: result.goals(Side.home),
          conceded: result.goals(Side.away),
          penalties: result.penaltyGoals(Side.home),
          penaltiesConceded: result.penaltyGoals(Side.away),
          isWon: result.winner == Side.home,
          playedAt: DateTime.now(),
          mySide: Side.home,
          result: result,
        ),
      );
    }
    if (_store.addPack(Pack.first)) _gift.value = placeOnScreen(_giftKey);
    _isHandOver = true;
    _store.finishTutorial();
  }

  GameStore get _store => widget.store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) => AnimatedSwitcher(
      duration: _isHandOver ? Duration.zero : const Duration(milliseconds: 350),
      child: _screen(),
    ),
  );

  Widget _screen() {
    if (!_isIntroDone) {
      return IntroScreen(
        star: widget.players.first,
        isShort: _store.isTutorialDone,
        onDone: () => setState(() => _isIntroDone = true),
      );
    }
    // A club from before the story starts over with it.
    if (_store.keeper == null || _store.club == null) {
      return StoryScreen(onDone: _found);
    }
    if (!_store.isTutorialDone) {
      return TutorialScreen(
        players: widget.players,
        club: _store.club,
        keeper: _store.keeper,
        isFirstMatch: true,
        gift: Pack.first,
        giftKey: _giftKey,
        onResult: (result) => _firstMatch = result,
        onDone: _finishFirstMatch,
      );
    }
    return HomeScreen(
      store: _store,
      players: widget.players,
      gift: _gift,
      // The ticket looks for a rival first; for now it always finds the bot.
      onPlay: () => Navigator.push(context, _matchRoute(search: true)),
      onPractice: () => Navigator.push(context, _matchRoute()),
      onFriend: switch (widget.lobby) {
        null => null,
        final lobby => () => Navigator.push(context, _lobbyRoute(lobby)),
      },
      onSettings: () => Navigator.push(
        context,
        StageRoute<void>(
          (context) => SettingsScreen(store: _store, onTutorial: _openTutorial),
        ),
      ),
    );
  }

  void _openTutorial() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (context) => TutorialScreen(
        players: widget.players,
        club: _store.club,
        keeper: _store.keeper,
        onDone: () => Navigator.pop(context),
      ),
    ),
  );

  Route<void> _lobbyRoute(Lobby lobby) => StageRoute<void>(
    (context) => LobbyScreen(
      lobby: lobby,
      club: _store.club!,
      onMatch: (link) => Navigator.pushReplacement(
        context,
        _flowRoute(
          rival: link.info.clubs[link.info.mySide.other]!,
          createRoom: () => OnlineMatchRoom(link, players: widget.players),
          again: () => _lobbyRoute(lobby),
        ),
      ),
    ),
  );

  /// A match against the bot, for a club that does not wear my colours.
  Route<void> _matchRoute({bool search = false}) {
    final club = _store.club!;
    final rivals = [
      for (final rival in botClubs)
        if (rival.crest.kit != club.crest.kit && rival.code != club.code) rival,
    ];
    final rival = rivals[Random().nextInt(rivals.length)];
    return _flowRoute(
      rival: rival,
      createRoom: () => BotMatchRoom(
        players: widget.players,
        clubs: {Side.home: club, Side.away: rival},
      ),
      again: _matchRoute,
      searchMs: search ? 2500 + Random().nextInt(2500) : 0,
    );
  }

  Route<void> _flowRoute({
    required Club rival,
    required MatchRoom Function() createRoom,
    required Route<void> Function() again,
    int searchMs = 0,
  }) => StageRoute<void>(
    (context) => MatchFlow(
      searchMs: searchMs,
      store: _store,
      rival: rival,
      createRoom: createRoom,
      onGift: (place) => _gift.value = place,
      onAgain: () => Navigator.pushReplacement(context, again()),
    ),
  );
}
