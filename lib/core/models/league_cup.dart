import 'dart:math';

import 'league.dart';

/// Two members who meet in a cup; a place is null until it is known.
class CupTie {
  const CupTie(this.home, this.away, {this.result, this.winner});

  final String? home, away;

  /// Null before it is played, and for one who goes through without a rival.
  final LeagueResult? result;
  final String? winner;

  int? goals(String uid) => switch (result) {
    null => null,
    final result => result.home == uid ? result.homeGoals : result.awayGoals,
  };

  bool get isOpen => winner == null && home != null && away != null;

  bool has(String uid) => home == uid || away == uid;
  String? rivalOf(String uid) => home == uid ? away : home;
}

/// A knock-out cup of a league.
class LeagueCup {
  LeagueCup({
    required this.id,
    required this.owner,
    required this.players,
    this.order = const [],
    this.isDone = false,
    this.at = 0,
    List<LeagueResult> results = const [],
  }) : rounds = _rounds(order, [
         for (final result in results)
           if (result.cup == id) result,
       ]);

  /// A cup that is over, from its [results] alone: the last one was its
  /// final, and every player in it came from the match before.
  LeagueCup.past(this.id, List<LeagueResult> results, {this.at = 0})
    : owner = '',
      players = const [],
      order = const [],
      isDone = true,
      rounds = _past([
        for (final result in results)
          if (result.cup == id) result,
      ]);

  static const maxPlayers = 8, minPlayers = 2;

  final String id, owner;

  /// In the order they joined.
  final List<String> players;

  /// The draw; empty until the owner starts the cup.
  final List<String> order;

  /// When it was founded, or won.
  final int at;

  /// Over, so the next one can be founded.
  final bool isDone;

  /// The first round first, the final last.
  final List<List<CupTie>> rounds;

  bool get isStarted => order.isNotEmpty;
  bool get isFull => players.length >= maxPlayers;
  String? get winner => rounds.isEmpty ? null : rounds.last.single.winner;

  /// Whether [uid] still has something to play for.
  bool keeps(String uid) =>
      !isDone &&
      winner == null &&
      players.contains(uid) &&
      !rounds.any(
        (round) => round.any(
          (tie) => tie.has(uid) && tie.winner != null && tie.winner != uid,
        ),
      );

  /// The match [uid] has to play now.
  CupTie? nextOf(String uid) {
    for (final round in rounds) {
      for (final tie in round) {
        if (tie.isOpen && tie.has(uid)) return tie;
      }
    }
    return null;
  }

  static List<List<CupTie>> _past(List<LeagueResult> results) {
    if (results.isEmpty) return const [];
    final played = [...results]..sort((a, b) => a.at.compareTo(b.at));
    int before(String uid, int index) => played.lastIndexWhere(
      (result) => result.home == uid || result.away == uid,
      index - 1,
    );
    int depth(int index) => [
      for (final uid in [played[index].home, played[index].away])
        if (index > 0)
          if (before(uid, index) case final last when last >= 0)
            1 + depth(last),
      1,
    ].reduce(max);

    final last = played.length - 1;
    final rounds = [for (var i = depth(last); i > 0; i--) <CupTie>[]];
    void add(int index, int round) {
      final result = played[index];
      rounds[round].add(
        CupTie(result.home, result.away, result: result, winner: result.winner),
      );
      if (round == 0) return;
      for (final uid in [result.home, result.away]) {
        final last = index == 0 ? -1 : before(uid, index);
        last < 0
            ? rounds[round - 1].add(CupTie(uid, null, winner: uid))
            : add(last, round - 1);
      }
    }

    add(last, rounds.length - 1);
    return rounds;
  }

  static List<List<CupTie>> _rounds(
    List<String> order,
    List<LeagueResult> results,
  ) {
    if (order.length < minPlayers) return const [];
    var ties = 1;
    while (ties * 2 < order.length) {
      ties *= 2;
    }
    CupTie tie(String? home, String? away) {
      for (final result in results) {
        if ((result.home == home && result.away == away) ||
            (result.home == away && result.away == home)) {
          return CupTie(home, away, result: result, winner: result.winner);
        }
      }
      return CupTie(home, away);
    }

    // Everybody has a tie of his own before one gets a second name, so
    // nobody waits for a rival that does not exist after the first round.
    final rounds = [
      [
        for (var i = 0; i < ties; i++)
          ties + i < order.length
              ? tie(order[i], order[ties + i])
              : CupTie(order[i], null, winner: order[i]),
      ],
    ];
    while (rounds.last.length > 1) {
      final last = rounds.last;
      rounds.add([
        for (var i = 0; i < last.length; i += 2)
          tie(last[i].winner, last[i + 1].winner),
      ]);
    }
    return rounds;
  }
}
