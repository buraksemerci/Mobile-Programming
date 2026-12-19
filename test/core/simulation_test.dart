import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/models/formation.dart';
import 'package:football_blind_draft/core/models/keeper_boost.dart';
import 'package:football_blind_draft/core/models/player_card.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/models/tactic.dart';
import 'package:football_blind_draft/core/models/team_plan.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/core/sim/match_simulator.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';

PlayerCard card(
  String id,
  Position position, {
  int overall = 75,
  PlayStyle style = PlayStyle.fast,
}) => PlayerCard(
  id: id,
  name: id,
  position: position,
  style: style,
  overall: overall,
  def: 75,
  atk: 75,
  pas: 75,
);

TeamPlan team(
  String prefix, {
  int overall = 75,
  Tactic tactic = Tactic.press,
  List<String> boosts = const [],
}) {
  const positions = [
    Position.cb,
    Position.cb,
    Position.wg,
    Position.am,
    Position.wg,
    Position.st,
  ];
  return TeamPlan(
    formation: Formation.f231,
    lineup: [
      for (final (i, position) in positions.indexed)
        card('$prefix$i', position, overall: overall),
    ],
    tactic: tactic,
    boostIds: boosts,
  );
}

void main() {
  const simulator = MatchSimulator();

  test('position penalties', () {
    final slots = Formation.f231.slots;
    final (cb, wing, middle, striker) = (
      slots[0],
      slots[2],
      slots[3],
      slots[5],
    );
    expect(positionPenalty(Position.cb, cb), 0);
    expect(positionPenalty(Position.am, middle), 0);
    expect(positionPenalty(Position.dm, cb), 3);
    expect(positionPenalty(Position.fb, wing), 3);
    expect(positionPenalty(Position.st, wing), 3);
    expect(positionPenalty(Position.am, striker), 3);
    expect(positionPenalty(Position.am, cb), 8);
    expect(positionPenalty(Position.st, cb), 15);
  });

  test('chemistry counts position, linked style and wanted style', () {
    final plan = team('a');
    expect(chemistryPoints(plan.formation, plan.lineup), [2, 2, 3, 2, 3, 2]);
    expect(teamScore(plan).chemistry, closeTo(14 / 18 * 4, 1e-9));
  });

  test('tactics beat each other in a circle', () {
    for (final tactic in Tactic.values) {
      final plan = team('a', tactic: tactic);
      double against(Tactic other) =>
          teamScore(plan, opponentTactic: other).tactic;
      expect(against(tactic), 0);
      expect(against(tactic.beats), 1.5);
      expect(against(tactic.beats.beats), -1.5);
    }
  });

  test('there are 20 boosts and no trio makes an unbeatable keeper', () {
    expect(keeperBoosts.map((b) => b.id).toSet(), hasLength(20));
    expect(
      keeperBoosts.where((b) => b.isUnlocked(matches: 0, wins: 0)),
      hasLength(4),
    );
    final star = card('s', Position.st);
    for (final tactic in Tactic.values) {
      final scores = [
        for (final b in keeperBoosts)
          if (b.against == null || b.against == tactic) b.score,
      ]..sort();
      expect(scores.reversed.take(3).reduce((a, b) => a + b), lessThan(2.5));
    }
    final savers = [...keeperBoosts]
      ..sort((a, b) => b.penaltySave.compareTo(a.penaltySave));
    final wall = team('b', boosts: [for (final b in savers.take(3)) b.id]);
    expect(MatchSimulator.penaltyChance(star, wall), greaterThan(0.6));
  });

  test('bestPlan never loses to the original order', () {
    final plan = team('a');
    final best = bestPlan(plan.lineup.reversed.toList());
    expect(teamScore(best).total, greaterThanOrEqualTo(teamScore(plan).total));
  });

  test('same seed, same match, also after JSON', () {
    for (var seed = 0; seed < 200; seed++) {
      final a = simulator.simulate(team('h'), team('a'), seed);
      final b = simulator.simulate(team('h'), team('a'), seed);
      final json = jsonEncode(a.toJson());
      expect(jsonEncode(b.toJson()), json);
      final copy = MatchResult.fromJson(
        jsonDecode(json) as Map<String, dynamic>,
      );
      expect(jsonEncode(copy.toJson()), json);
    }
  });

  test('matches are well formed', () {
    for (var seed = 0; seed < 3000; seed++) {
      final result = simulator.simulate(team('h'), team('a'), seed);
      final minutes = [for (final e in result.events) e.minute];
      expect(minutes.toSet(), hasLength(minutes.length));
      expect(result.events.first.type, MatchEventType.kickOff);
      expect(result.events.last.type, MatchEventType.fullTime);
      for (final event in result.events) {
        if (event.assistId != null) {
          expect(event.assistId, isNot(event.playerId));
        }
      }
      final isDraw = result.goals(Side.home) == result.goals(Side.away);
      expect(result.penalties.isNotEmpty, isDraw);
      if (isDraw) _checkShootout(result);
    }
  });

  for (final (gap, expected) in [(0, 50), (1, 54), (5, 70), (10, 85)]) {
    test('a $gap point better team wins about $expected%', () {
      final home = team('h', overall: 75 + gap);
      final away = team('a');
      var wins = 0;
      for (var seed = 0; seed < 10000; seed++) {
        if (simulator.simulate(home, away, seed).winner == Side.home) wins++;
      }
      printOnFailure('wins: ${wins / 100}%');
      expect(wins / 100, closeTo(expected, 2));
    });
  }
}

/// Replays the shoot-out: kicks alternate, the result is decided by the last
/// kick and not before it.
void _checkShootout(MatchResult result) {
  final kicks = result.penalties;
  final first = kicks.first.side;
  final goals = {Side.home: 0, Side.away: 0};
  final taken = {Side.home: 0, Side.away: 0};
  for (final (i, kick) in kicks.indexed) {
    expect(kick.side, i.isEven ? first : first.other);
    taken[kick.side] = taken[kick.side]! + 1;
    if (kick.scored) goals[kick.side] = goals[kick.side]! + 1;

    final lead = goals[first]! - goals[first.other]!;
    final bool decided;
    if (i < 10) {
      decided = lead > 5 - taken[first.other]! || -lead > 5 - taken[first]!;
    } else {
      decided = i.isOdd && lead != 0;
    }
    expect(decided, i == kicks.length - 1, reason: 'kick ${i + 1}');
  }
  expect(goals[result.winner], greaterThan(goals[result.winner.other]!));
}
