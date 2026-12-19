import 'dart:math';

import 'package:flutter/material.dart';

import '../core/models/club.dart';
import '../core/models/player_card.dart';
import '../core/models/side.dart';
import '../features/home/home_screen.dart';
import '../features/intro/intro_screen.dart';
import '../features/lobby/lobby_screen.dart';
import '../features/match/match_flow.dart';
import '../features/team/club_screen.dart';
import '../features/tutorial/tutorial_screen.dart';
import '../services/bot_match_room.dart';
import '../services/game_store.dart';
import '../services/lobby.dart';
import '../services/match_room.dart';
import '../services/online_match_room.dart';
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
  Widget build(BuildContext context) => MaterialApp(
    title: 'Football Blind Draft',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: _Start(players: players, store: store, lobby: lobby),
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

  GameStore get _store => widget.store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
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
    if (!_store.isTutorialDone) {
      return TutorialScreen(
        players: widget.players,
        club: _store.club,
        onDone: _store.finishTutorial,
      );
    }
    if (_store.club == null) return ClubScreen(onSaved: _store.saveClub);
    return HomeScreen(
      store: _store,
      onPlay: () => Navigator.push(context, _matchRoute()),
      onFriend: switch (widget.lobby) {
        null => null,
        final lobby => () => Navigator.push(context, _lobbyRoute(lobby)),
      },
      onTutorial: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (context) => TutorialScreen(
            players: widget.players,
            club: _store.club,
            onDone: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  Route<void> _lobbyRoute(Lobby lobby) => MaterialPageRoute<void>(
    builder: (context) => LobbyScreen(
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
  Route<void> _matchRoute() {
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
    );
  }

  Route<void> _flowRoute({
    required Club rival,
    required MatchRoom Function() createRoom,
    required Route<void> Function() again,
  }) => PageRouteBuilder<void>(
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => MatchFlow(
      store: _store,
      rival: rival,
      createRoom: createRoom,
      onAgain: () => Navigator.pushReplacement(context, again()),
    ),
  );
}
