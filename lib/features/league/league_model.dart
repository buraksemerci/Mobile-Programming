import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/models/league.dart';
import '../../core/models/league_cup.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';
import '../../services/game_store.dart';
import '../../services/leagues.dart';
import '../../services/lobby.dart';
import '../../services/room_link.dart';
import '../social/match_caller.dart';

/// My league: the table, the cup, the chat and the open calls in it.
class LeagueModel extends ChangeNotifier {
  LeagueModel(this._store, this._leagues, this.caller) {
    _watch();
  }

  /// The id of an open call to everybody.
  static const everybody = 'league';

  final GameStore _store;
  final Leagues _leagues;
  final MatchCaller caller;

  StreamSubscription<League?>? _changes;
  Timer? _retry;
  League? _league;
  bool _isDisposed = false, _wasListed = false;

  /// The cup this phone has already closed.
  String? _ended;

  /// The cup this phone has already told the chat of.
  String? _told;

  /// Null while there is none, or while it is on its way.
  League? get league => _league;

  /// Whether this phone belongs to a league, loaded or not.
  bool get isMember => _store.leagueCode != null;

  /// Playing for a cup leaves no time for other matches.
  bool get isInCup => switch (_league) {
    final league? => league.cup?.keeps(league.me) ?? false,
    null => false,
  };

  /// My match of the cup, once it is known who it is against.
  CupTie? get tie => switch (_league) {
    final league? when isInCup => league.cup!.nextOf(league.me),
    _ => null,
  };

  bool get hasNews => _league?.hasNews(_store.leagueSeenAt) ?? false;

  @override
  void dispose() {
    _isDisposed = true;
    _changes?.cancel();
    _retry?.cancel();
    super.dispose();
  }

  void _watch() {
    _changes?.cancel();
    _retry?.cancel();
    final code = _store.leagueCode;
    if (code == null) return;
    _changes = _leagues
        .watch(code)
        .listen(
          (league) {
            // The club has gone, or the league.
            if (league == null) {
              _forget();
              return;
            }
            // What was said before I came is not new.
            if (_league == null && _store.leagueSeenAt == 0) {
              _store.saveLeagueSeen(max(1, league.lastAt));
            }
            _league = league;
            _keepCall(league);
            _closeCup(league);
            notifyListeners();
          },
          // Offline: another try a little later.
          onError: (Object _) {
            _retry?.cancel();
            _retry = Timer(const Duration(seconds: 8), _watch);
          },
        );
  }

  /// The server takes my call back when it loses this phone for a while.
  void _keepCall(League league) {
    final isListed = league.callOf(league.me) != null;
    final isCalling =
        caller.calling == everybody ||
        league.member(caller.calling ?? '') != null;
    if (_wasListed && !isListed && isCalling) caller.cancel();
    _wasListed = isListed;
  }

  void _forget() {
    _changes?.cancel();
    _changes = null;
    _league = null;
    _store
      ..saveLeague(null)
      ..saveLeagueSeen(0);
    if (!_isDisposed) notifyListeners();
  }

  Future<void> _enter(String code) async {
    await _store.saveLeagueSeen(0);
    await _store.saveLeague(code);
    _watch();
    notifyListeners();
  }

  Future<void> found(String name) async =>
      _enter(await _leagues.found(name, _store.club!));

  Future<void> join(String code) async {
    await _leagues.join(code, _store.club!);
    await _enter(code);
  }

  Future<void> leave() async {
    final code = _store.leagueCode;
    if (code == null) return;
    caller.cancel();
    await _leagues.leave(code);
    _forget();
  }

  /// False when it did not go out.
  Future<bool> _try(Future<void> Function(String code) action) async {
    final code = _store.leagueCode;
    if (code == null) return false;
    try {
      await action(code);
      return true;
    } on LobbyException {
      return false;
    }
  }

  Future<bool> say(String text) async {
    final words = text.trim();
    if (words.isEmpty) return false;
    return _try((code) => _leagues.say(code, words));
  }

  void see() {
    final last = _league?.lastAt ?? 0;
    if (last <= _store.leagueSeenAt) return;
    _store.saveLeagueSeen(last);
    notifyListeners();
  }

  /// Puts an open match in the chat, or takes it back.
  void toggleCall() {
    if (caller.calling == everybody) return caller.cancel();
    if (isInCup) return;
    final code = _league!.code;
    caller.call(
      everybody,
      isFinal: false,
      publish: (room) => _leagues.call(code, room: room),
      withdraw: () => _leagues.hangUp(code),
      report: _report,
    );
  }

  /// Goes to the match a member waits for.
  Future<bool> answer(LeagueCall call) => caller.join(
    call.room,
    report: call.to == null ? _report : _reportCup(_league?.cup?.id),
  );

  /// My next match of the cup: to my rival when he waits, else I wait.
  void playTie(CupTie tie) {
    final league = _league!, rival = tie.rivalOf(league.me)!;
    if (caller.calling == rival) return caller.cancel();
    final call = league.callOf(rival);
    if (call != null && call.to == league.me) {
      answer(call);
      return;
    }
    caller.call(
      rival,
      isFinal: true,
      publish: (room) => _leagues.call(league.code, room: room, to: rival),
      withdraw: () => _leagues.hangUp(league.code),
      report: _reportCup(league.cup!.id),
    );
  }

  Future<bool> foundCup() => _try(_leagues.foundCup);

  Future<bool> joinCup() => _try(_leagues.joinCup);

  /// Draws who meets whom.
  Future<bool> startCup() async {
    final order = _league!.cup!.players.take(LeagueCup.maxPlayers).toList()
      ..shuffle();
    final id = _league!.cup!.id;
    return _try((code) async {
      await _leagues.startCup(code, order);
      await _leagues.say(code, CupNews.drawn(id));
    });
  }

  /// The owner stops a cup that does not go on.
  Future<bool> endCup() => _try(_leagues.endCup);

  /// After the final the next cup can be founded.
  void _closeCup(League league) {
    final cup = league.cup;
    if (cup == null || cup.winner == null) return;
    // The champion's phone tells the chat, where the cup is kept.
    if (cup.winner == league.me &&
        !league.isCupTold(cup.id) &&
        _told != cup.id) {
      _told = cup.id;
      unawaited(_try((code) => _leagues.say(code, CupNews.won(cup.id))));
    }
    if (cup.isDone) return;
    if (_ended == cup.id || !cup.players.contains(league.me)) return;
    _ended = cup.id;
    unawaited(endCup());
  }

  /// Any other match between two members counts too, as one between friends.
  void reportFriendly(RoomInfo info, MatchResult result) {
    final league = _league;
    if (league == null) return;
    if (info.players.values.any((uid) => league.member(uid) == null)) return;
    _report(info, result);
  }

  /// The whole match again; only its goals when the server has no more.
  Future<(MatchResult, List<PlayerCard>)> replay(LeagueResult result) async {
    try {
      if (await _leagues.played(result) case final played?) {
        final again = played.play();
        if (again.goals(Side.home) == result.homeGoals &&
            again.goals(Side.away) == result.awayGoals) {
          return (
            again,
            [
              for (final plans in [played.before, played.after])
                for (final plan in plans.values) ...plan.lineup,
            ],
          );
        }
      }
    } on Object {
      // The score is still known.
    }
    final again = MatchResult(
      events: [
        for (final (side, goals) in [
          (Side.home, result.homeGoals),
          (Side.away, result.awayGoals),
        ])
          for (var i = 0; i < goals; i++)
            MatchEvent(90, MatchEventType.goal, side: side),
      ],
      penalties: [
        if (result.isHomeWinner case final isHome?)
          PenaltyKick(isHome ? Side.home : Side.away, '', scored: true),
      ],
    );
    return (again, const <PlayerCard>[]);
  }

  Report _reportCup(String? cup) =>
      (info, result) => _report(info, result, cup);

  /// Puts a finished match in the league.
  void _report(RoomInfo info, MatchResult result, [String? cup]) {
    final home = result.goals(Side.home), away = result.goals(Side.away);
    final winner = result.winner;
    // Refused when the other phone was first.
    unawaited(
      _try(
        (code) => _leagues.report(
          code,
          LeagueResult(
            match: info.match,
            room: info.code,
            home: info.players[Side.home]!,
            away: info.players[Side.away]!,
            homeGoals: home,
            awayGoals: away,
            isHomeWinner: home == away && winner != null
                ? winner == Side.home
                : null,
            cup: cup,
          ),
        ),
      ),
    );
  }
}
