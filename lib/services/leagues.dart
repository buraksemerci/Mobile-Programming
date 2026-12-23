import '../core/models/club.dart';
import '../core/models/league.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/sim/match_result.dart';
import '../core/sim/match_run.dart';
import '../core/sim/penalty_duel.dart';

/// Everything a match follows from: played again it is the same match.
class PlayedMatch {
  const PlayedMatch({
    required this.seed,
    required this.isFinal,
    required this.before,
    required this.after,
    this.zones = const [],
  });

  final int seed;
  final bool isFinal;

  /// The plans of both halves.
  final Map<Side, TeamPlan> before, after;

  /// What both chose for every kick of the shoot-out, if there was one.
  final List<Map<Side, PenaltyZone>> zones;

  MatchResult play() {
    final run = MatchRun(before, seed, isFinal: isFinal)..firstHalf();
    final result = run.secondHalf(after, hasShootout: false);
    if (result.winner != null || zones.isEmpty) return result;
    final duel = PenaltyDuel(after, seed);
    for (final zone in zones) {
      if (duel.isOver) break;
      final side = duel.side;
      duel.play(shot: zone[side]!, dive: zone[side.other]!);
    }
    return result.withPenalties(duel.kicks);
  }
}

/// Where leagues of friends are kept. Everything throws a `LobbyException`
/// when it cannot be done.
abstract interface class Leagues {
  /// Completes with the code of the new league.
  Future<String> found(String name, Club club);

  Future<void> join(String code, Club club);

  Future<void> leave(String code);

  /// The league after every change; null once I am not in it.
  Stream<League?> watch(String code);

  Future<void> say(String code, String text);

  /// Tells the league that I wait in [room]; for a cup match only [to] can
  /// come. It is taken back by the server when this phone is gone.
  Future<void> call(String code, {required String room, String? to});

  Future<void> hangUp(String code);

  /// Both phones report a match; the first one counts.
  Future<void> report(String code, LeagueResult result);

  /// What a match was played with, for a look back at it; null when the
  /// server does not have it, as after a walkover.
  Future<PlayedMatch?> played(LeagueResult result);

  /// Founds a cup and joins it.
  Future<void> foundCup(String code);

  Future<void> joinCup(String code);

  /// Only for its owner: the draw is made with [order].
  Future<void> startCup(String code, List<String> order);

  /// The next cup can be founded: after the final, or by the owner before.
  Future<void> endCup(String code);
}
