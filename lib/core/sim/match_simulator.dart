import 'dart:math';

import '../models/player_card.dart';
import '../models/side.dart';
import '../models/team_plan.dart';
import 'match_result.dart';
import 'team_score.dart';

class MatchSimulator {
  const MatchSimulator();

  static const averageGoals = 1.6;
  static const scoreWeight = 0.115;

  /// The same plans and [seed] always give the same match.
  MatchResult simulate(TeamPlan home, TeamPlan away, int seed) {
    final random = Random(seed);
    final plans = {Side.home: home, Side.away: away};
    final scores = {
      Side.home: teamScore(home, opponentTactic: away.tactic).total,
      Side.away: teamScore(away, opponentTactic: home.tactic).total,
    };
    final gap = scores[Side.home]! - scores[Side.away]!;
    final goals = {
      Side.home: _poisson(expectedGoals(gap), random),
      Side.away: _poisson(expectedGoals(-gap), random),
    };

    return MatchResult(
      teamScores: scores,
      events: _events(plans, goals, gap, random),
      penalties: goals[Side.home] == goals[Side.away]
          ? _shootout(plans, random)
          : const [],
    );
  }

  /// Average goals of a team that is [gap] points better than its opponent.
  static double expectedGoals(double gap) =>
      averageGoals * exp(scoreWeight * gap / 2);

  /// Chance that [taker] scores against a keeper with [keeper]'s boosts.
  static double penaltyChance(PlayerCard taker, TeamPlan keeper) {
    final saves = keeper.boosts.fold(0.0, (sum, b) => sum + b.penaltySave);
    return (0.75 + (taker.atk - 75) * 0.004 - saves).clamp(0.5, 0.92);
  }

  int _poisson(double mean, Random random) {
    final limit = exp(-mean);
    var count = 0;
    var product = random.nextDouble();
    while (product > limit) {
      count++;
      product *= random.nextDouble();
    }
    return count;
  }

  PlayerCard _pick(
    Iterable<PlayerCard> cards,
    int Function(PlayerCard) stat,
    Random random,
  ) {
    // Squaring makes the specialists stand out.
    final weights = {for (final card in cards) card: stat(card) * stat(card)};
    var ticket = random.nextInt(weights.values.reduce((a, b) => a + b));
    for (final MapEntry(key: card, value: weight) in weights.entries) {
      ticket -= weight;
      if (ticket < 0) return card;
    }
    throw StateError('unreachable');
  }

  List<MatchEvent> _events(
    Map<Side, TeamPlan> plans,
    Map<Side, int> goals,
    double gap,
    Random random,
  ) {
    // Minutes 1, 45 and 90 belong to the whistle.
    final minutes = [
      for (var minute = 2; minute < 90; minute++)
        if (minute != 45) minute,
    ]..shuffle(random);

    final events = <MatchEvent>[
      const MatchEvent(1, MatchEventType.kickOff),
      const MatchEvent(45, MatchEventType.halfTime),
      const MatchEvent(90, MatchEventType.fullTime),
    ];

    for (final side in Side.values) {
      final lineup = plans[side]!.lineup;
      for (var i = 0; i < goals[side]!; i++) {
        final scorer = _pick(lineup, (c) => c.atk, random);
        final others = lineup.where((card) => card != scorer);
        events.add(
          MatchEvent(
            minutes.removeLast(),
            MatchEventType.goal,
            side: side,
            playerId: scorer.id,
            assistId: random.nextDouble() < 0.75
                ? _pick(others, (c) => c.pas, random).id
                : null,
          ),
        );
      }
    }

    final homeShare =
        expectedGoals(gap) / (expectedGoals(gap) + expectedGoals(-gap));
    final chances = 6 + random.nextInt(4);
    for (var i = 0; i < chances; i++) {
      final side = random.nextDouble() < homeShare ? Side.home : Side.away;
      events.add(
        MatchEvent(
          minutes.removeLast(),
          random.nextBool() ? MatchEventType.save : MatchEventType.miss,
          side: side,
          playerId: _pick(plans[side]!.lineup, (c) => c.atk, random).id,
        ),
      );
    }

    final bookings = random.nextInt(3);
    for (var i = 0; i < bookings; i++) {
      final side = Side.values[random.nextInt(2)];
      events.add(
        MatchEvent(
          minutes.removeLast(),
          MatchEventType.card,
          side: side,
          playerId: _pick(plans[side]!.lineup, (c) => c.def, random).id,
        ),
      );
    }

    return events..sort((a, b) => a.minute.compareTo(b.minute));
  }

  /// Five kicks each, ending early once decided, then sudden death.
  List<PenaltyKick> _shootout(Map<Side, TeamPlan> plans, Random random) {
    final takers = {
      for (final side in Side.values)
        side: [...plans[side]!.lineup]..sort((a, b) => b.atk.compareTo(a.atk)),
    };
    final first = Side.values[random.nextInt(2)];
    final scored = {Side.home: 0, Side.away: 0};
    final taken = {Side.home: 0, Side.away: 0};
    final kicks = <PenaltyKick>[];

    bool decided() {
      final lead = scored[first]! - scored[first.other]!;
      if (taken[first]! >= 5 && taken[first] == taken[first.other]) {
        return lead != 0;
      }
      if (taken[first]! > 5) return false;
      return lead > 5 - taken[first.other]! || -lead > 5 - taken[first]!;
    }

    while (!decided()) {
      final side = taken[first] == taken[first.other] ? first : first.other;
      final taker = takers[side]![taken[side]! % takers[side]!.length];
      final isGoal =
          random.nextDouble() < penaltyChance(taker, plans[side.other]!);
      kicks.add(PenaltyKick(side, taker.id, scored: isGoal));
      taken[side] = taken[side]! + 1;
      if (isGoal) scored[side] = scored[side]! + 1;
    }
    return kicks;
  }
}
