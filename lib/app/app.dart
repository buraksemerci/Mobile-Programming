import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
import '../features/match/penalty_practice.dart';
import '../features/settings/settings_screen.dart';
import '../features/pack/guide.dart';
import '../features/social/friends_screen.dart';
import '../features/social/match_caller.dart';
import '../features/social/social.dart';
import '../features/story/story_screen.dart';
import '../features/tutorial/tutorial_screen.dart';
import '../services/bot_match_room.dart';
import '../services/friends.dart';
import '../services/game_store.dart';
import '../services/leagues.dart';
import '../services/lobby.dart';
import '../services/room_link.dart';
import '../services/match_room.dart';
import '../services/online_match_room.dart';
import 'haptics.dart';
import 'sounds.dart';
import 'stage.dart';
import 'widgets/table_surface.dart';
import 'text.dart';
import 'theme.dart';

class FootballBlindDraftApp extends StatefulWidget {
  const FootballBlindDraftApp({
    super.key,
    required this.players,
    required this.store,
    this.lobby,
    this.leagues,
    this.friends,
  });

  final List<PlayerCard> players;
  final GameStore store;

  /// Null while playing online is not set up.
  final Lobby? lobby;
  final Leagues? leagues;
  final Friends? friends;

  @override
  State<FootballBlindDraftApp> createState() => _FootballBlindDraftAppState();
}

class _FootballBlindDraftAppState extends State<FootballBlindDraftApp> {
  late final Social? _social = switch (widget) {
    FootballBlindDraftApp(
      :final store,
      :final lobby?,
      :final leagues?,
      :final friends?,
    ) =>
      Social(store, lobby, leagues, friends),
    _ => null,
  };

  @override
  void dispose() {
    _social?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, home) {
      Haptics.isOn = widget.store.hasVibration;
      Sounds.isOn = widget.store.hasSound;
      Sounds.hasMusic = widget.store.hasMusic;
      return MaterialApp(
        title: 'Football Blind Draft',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: switch (widget.store.language) {
          null => null,
          final code => Locale(code),
        },
        localizationsDelegates: AppText.localizationsDelegates,
        supportedLocales: AppText.supportedLocales,
        // One paper pitch under every screen; it never moves.
        builder: (context, navigator) => AnnotatedRegion(
          value: SystemUiOverlayStyle.dark,
          child: Stack(
            children: [
              const Positioned.fill(child: TableSurface()),
              ?navigator,
              if (_social case final social?)
                Positioned.fill(child: Notices(social)),
            ],
          ),
        ),
        home: home,
      );
    },
    child: _Start(
      players: widget.players,
      store: widget.store,
      lobby: widget.lobby,
      social: _social,
    ),
  );
}

/// What the app opens with: the intro, then the tutorial and the club until
/// both are done, then the main menu.
class _Start extends StatefulWidget {
  const _Start({
    required this.players,
    required this.store,
    required this.lobby,
    required this.social,
  });

  final List<PlayerCard> players;
  final GameStore store;
  final Lobby? lobby;
  final Social? social;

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

  final _home = GlobalKey<HomeScreenState>();

  Social? get _social => widget.social;

  /// Somebody came to my call, or I went to his: whatever is open, the match
  /// comes in.
  void _enter(ArrangedMatch match) {
    final link = match.link, home = _home.currentState;
    if (home == null) return link.close();
    FocusManager.instance.primaryFocus?.unfocus();
    final rival = link.info.clubs[link.info.mySide.other]!;
    if (match.isMyCall) _social!.showAccepted(rival);
    home.enter(
      _flowRoute(
        rival: rival,
        createRoom: () => OnlineMatchRoom(link, players: widget.players),
        onResult: match.onResult ?? _friendly(link),
      ),
    );
  }

  /// Tells the league when the two of a match are both in it.
  ValueChanged<MatchResult>? _friendly(RoomLink link) => switch (_social) {
    null => null,
    final social => (result) => social.league.reportFriendly(link.info, result),
  };

  Route<void> _friendsRoute() =>
      StageRoute<void>((context) => FriendsScreen(friends: _social!.friends));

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
        onDone: () {
          Sounds.openMenu();
          setState(() => _isIntroDone = true);
        },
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
    // Nothing can come in before there is a menu to come in over.
    if (_social?.caller case final caller? when caller.onMatch == null) {
      scheduleMicrotask(() => caller.onMatch = _enter);
    }
    return HomeScreen(
      key: _home,
      store: _store,
      players: widget.players,
      gift: _gift,
      league: _social?.league,
      friends: _social?.friends,
      onSocial: _social == null
          ? null
          : () => Navigator.push(context, _friendsRoute()),
      // The ticket looks for a rival first; for now it always finds the bot.
      onPlay: () => Navigator.push(context, _matchRoute(search: true)),
      onPractice: () => Navigator.push(context, _matchRoute()),
      onPenalties: () {
        final rival = _drawRival();
        return Navigator.push(
          context,
          StageRoute<void>(
            (context) => Playing(
              caller: _social?.caller,
              child: PenaltyPractice(
                store: _store,
                players: widget.players,
                rival: rival,
              ),
            ),
          ),
        );
      },
      onFriend: switch (widget.lobby) {
        null => null,
        final lobby => () => Navigator.push(context, _lobbyRoute(lobby)),
      },
      onSettings: () => Navigator.push(
        context,
        StageRoute<void>(
          (context) => SettingsScreen(store: _store, tutorial: _tutorialRoute),
        ),
      ),
    );
  }

  Route<void> _tutorialRoute() => StageRoute<void>(
    (context) => Playing(
      caller: _social?.caller,
      child: TutorialScreen(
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
      friends: _social?.friends,
      onFriends: _social == null
          ? null
          : () => Navigator.push(context, _friendsRoute()),
      onMatch: (link) => Navigator.pushReplacement(
        context,
        _flowRoute(
          rival: link.info.clubs[link.info.mySide.other]!,
          createRoom: () => OnlineMatchRoom(link, players: widget.players),
          again: () => _lobbyRoute(lobby),
          onResult: _friendly(link),
        ),
      ),
    ),
  );

  /// A bot's club that does not wear my colours.
  Club _drawRival() {
    final club = _store.club!;
    final rivals = [
      for (final rival in botClubs)
        if (rival.crest.kit != club.crest.kit && rival.code != club.code) rival,
    ];
    return rivals[Random().nextInt(rivals.length)];
  }

  /// A match against the bot.
  Route<void> _matchRoute({bool search = false}) {
    final club = _store.club!, rival = _drawRival();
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
    Route<void> Function()? again,
    ValueChanged<MatchResult>? onResult,
    int searchMs = 0,
  }) => StageRoute<void>(
    (context) => Playing(
      caller: _social?.caller,
      child: MatchFlow(
        searchMs: searchMs,
        store: _store,
        rival: rival,
        createRoom: createRoom,
        onGift: (place) => _gift.value = place,
        onResult: onResult,
        onAgain: again == null
            ? null
            : () => Navigator.pushReplacement(context, again()),
      ),
    ),
  );
}
