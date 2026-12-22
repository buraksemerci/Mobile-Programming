import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/models/formation.dart';
import 'package:football_blind_draft/core/models/keeper_boost.dart';
import 'package:football_blind_draft/core/models/player_card.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/models/tactic.dart';
import 'package:football_blind_draft/core/models/team_plan.dart';
import 'package:football_blind_draft/core/sim/chemistry.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/core/sim/match_run.dart';
import 'package:football_blind_draft/core/sim/engine/match_engine.dart';
import 'package:football_blind_draft/core/sim/engine/exact_math.dart' as exact;

import 'dart:math' as math;

import 'package:football_blind_draft/core/sim/team_score.dart';

PlayerCard card(
  String id,
  Position position, {
  int overall = 75,
  PlayStyle style = PlayStyle.fast,
  int def = 75,
  int pas = 75,
}) => PlayerCard(
  id: id,
  name: id,
  position: position,
  style: style,
  tier: CardTier.silver,
  overall: overall,
  def: def,
  atk: 75,
  pas: pas,
);

PlayerCard tierCard(String id, CardTier tier, int overall) => PlayerCard(
  id: id,
  name: id,
  position: Position.cm,
  style: PlayStyle.fast,
  tier: tier,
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
    Position.lw,
    Position.cm,
    Position.rw,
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

/// A whole match, with the same plans in both halves unless told otherwise.
/// A whole match, with the same plans in both halves unless told otherwise.
MatchResult play(
  TeamPlan home,
  TeamPlan away,
  int seed, {
  bool isFinal = false,
  TeamPlan? homeAfter,
}) {
  final run = MatchRun(
    {Side.home: home, Side.away: away},
    seed,
    isFinal: isFinal,
  )..firstHalf();
  return run.secondHalf({Side.home: homeAfter ?? home, Side.away: away});
}

TeamPlan change(TeamPlan plan, {List<PlayerCard>? lineup, bool? isAllOut}) =>
    TeamPlan(
      formation: plan.formation,
      lineup: lineup ?? plan.lineup,
      tactic: plan.tactic,
      boostIds: plan.boostIds,
      isAllOut: isAllOut ?? plan.isAllOut,
    );

String _fingerprint(MatchResult r) => jsonEncode([
  for (final e in r.events) e.toJson(),
  for (final k in r.penalties) k.toJson(),
  r.stats,
]);

void main() {
  test('position penalties', () {
    final slots = Formation.f231.slots;
    final (cb, wing, middle, striker) = (
      slots[0],
      slots[2],
      slots[3],
      slots[5],
    );
    expect(positionPenalty(Position.cb, cb), 0);
    expect(positionPenalty(Position.cm, middle), 0);
    expect(positionPenalty(Position.cam, middle), 3);
    expect(positionPenalty(Position.rw, wing), 3);
    expect(positionPenalty(Position.cdm, cb), 3);
    expect(positionPenalty(Position.lb, wing), 3);
    expect(positionPenalty(Position.rb, wing), 3);
    expect(positionPenalty(Position.st, wing), 3);
    expect(positionPenalty(Position.cam, striker), 3);
    expect(positionPenalty(Position.cam, cb), 8);
    expect(positionPenalty(Position.st, cb), 15);
  });

  test('neighbours bond over passing, pace, defending and leading', () {
    final plain = card('a', Position.cm, style: PlayStyle.technical);
    final passer = card('b', Position.cm, pas: 85, style: PlayStyle.technical);
    final runner = card('c', Position.lw);
    final wall = card('d', Position.cb, def: 85, style: PlayStyle.physical);
    final leader = card('e', Position.cb, style: PlayStyle.leader);
    expect(bondBetween(passer, passer), BondType.pass);
    expect(bondBetween(runner, passer), BondType.run);
    expect(bondBetween(wall, wall), BondType.wall);
    expect(bondBetween(plain, leader), BondType.leader);
    expect(bondBetween(plain, passer), isNull);
    expect(bondBetween(plain, runner), isNull);
  });

  test('a tactic is worth most with the players for it', () {
    final fast = team('a', tactic: Tactic.counter);
    final wrong = team('a');
    expect(teamScore(fast).tactic, 2);
    expect(teamScore(wrong).tactic, 0);
    expect(bestTactic(fast.lineup), Tactic.counter);
  });

  test('guessing the tactic of the opponent matters little', () {
    for (final tactic in Tactic.values) {
      final plan = team('a', tactic: tactic);
      double against(Tactic other) =>
          teamScore(plan, opponentTactic: other).tactic -
          teamScore(plan).tactic;
      expect(against(tactic), 0);
      expect(against(tactic.beats), 0.5);
      expect(against(tactic.beats.beats), -0.5);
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
    expect(MatchEngine.penaltyChance(star, wall), greaterThan(0.6));
  });

  test('bestPlan never loses to the original order', () {
    final plan = team('a');
    final best = bestPlan(plan.lineup.reversed.toList());
    expect(teamScore(best).total, greaterThanOrEqualTo(teamScore(plan).total));
  });

  test('bestPlan leaves the weakest out, and tired stars at half time', () {
    expect([tiredPoints(1), tiredPoints(.6), tiredPoints(.3)], [0, 8, 14]);
    final squad = [
      for (var i = 0; i < 5; i++) tierCard('s$i', CardTier.silver, 80),
      tierCard('star', CardTier.gold, 82),
      tierCard('sub', CardTier.bronze, 77),
      tierCard('weak', CardTier.bronze, 67),
    ];
    final first = bestPlan(squad);
    expect(first.lineup, isNot(contains(squad[6])));
    final second = bestPlan(
      squad,
      tired: {for (final card in first.lineup) card: 8},
    );
    expect(second.lineup, contains(squad[6]));
    expect(second.lineup, isNot(contains(squad[7])));
  });

  test('a plan survives JSON', () {
    final plan = change(team('a'), isAllOut: true);
    final json = jsonEncode(plan.toJson());
    final copy = TeamPlan.fromJson(jsonDecode(json) as Map<String, dynamic>);
    expect(jsonEncode(copy.toJson()), json);
  });

  test('exact math agrees with dart:math', () {
    for (var i = -300; i < 300; i++) {
      final v = i / 30;
      expect(exact.sin(v), closeTo(math.sin(v), 1e-9));
      expect(exact.cos(v), closeTo(math.cos(v), 1e-9));
      expect(exact.atan2(v, .7), closeTo(math.atan2(v, .7), 1e-9));
      expect(
        exact.exp(v / 4),
        closeTo(math.exp(v / 4), math.exp(v / 4) * 1e-9),
      );
    }
  });

  test('same plans and seed, same match', () {
    for (var seed = 0; seed < 20; seed++) {
      expect(
        _fingerprint(play(team('h'), team('a'), seed)),
        _fingerprint(play(team('h'), team('a'), seed)),
      );
    }
    expect(
      _fingerprint(play(team('h'), team('a'), 1)),
      isNot(_fingerprint(play(team('h'), team('a'), 2))),
    );
  });

  test('a change at half time leaves the first half alone', () {
    final home = team('h');
    final sub = card('sub', Position.st, overall: 85);
    final changed = change(home, lineup: [...home.lineup.take(5), sub]);
    for (var seed = 0; seed < 20; seed++) {
      List<String> firstHalf(MatchResult r) => [
        for (final e in r.events.takeWhile(
          (e) => e.type != MatchEventType.halfTime,
        ))
          jsonEncode(e.toJson()),
      ];
      final result = play(home, team('a'), seed, homeAfter: changed);
      expect(firstHalf(result), firstHalf(play(home, team('a'), seed)));
      final on = result.events.singleWhere(
        (e) => e.type == MatchEventType.substitution,
      );
      expect((on.playerId, on.assistId), ('sub', 'h5'));
      for (final e in result.events) {
        if (e.minute < 46) expect(e.playerId, isNot('sub'));
        if (e.minute > 46) expect(e.playerId, isNot('h5'));
      }
    }
  });

  test('matches are well formed', () {
    for (var seed = 0; seed < 40; seed++) {
      final result = play(team('h'), team('a'), seed);
      expect(result.events.first.type, MatchEventType.kickOff);
      expect(result.events.last.type, MatchEventType.fullTime);
      final minutes = [for (final e in result.events) e.minute];
      for (var i = 1; i < minutes.length; i++) {
        expect(minutes[i], greaterThanOrEqualTo(minutes[i - 1]));
      }
      for (final e in result.events) {
        if (e.assistId != null) expect(e.assistId, isNot(e.playerId));
        expect(e.extra, lessThan(9));
      }
      expect(result.periods, hasLength(2));
      final last = result.periods.last.frames.last.score;
      expect([result.goals(Side.home), result.goals(Side.away)], last);
      expect(result.penalties, isEmpty);
      expect(result.star, isNotNull);
      final isDraw = result.goals(Side.home) == result.goals(Side.away);
      expect(result.winner == null, isDraw);
    }
  });

  test('a final always has a winner', () {
    var extra = 0, shootouts = 0;
    for (var seed = 0; seed < 120; seed++) {
      final result = play(team('h'), team('a'), seed, isFinal: true);
      expect(result.winner, isNotNull);
      if (result.periods.length == 3) extra++;
      if (result.penalties.isNotEmpty) {
        shootouts++;
        expect(result.goals(Side.home), result.goals(Side.away));
        _checkShootout(result);
      }
    }
    expect(extra, greaterThan(shootouts));
    expect(shootouts, greaterThan(0));
  });

  test('the better team wins more often', () {
    var points = 0.0;
    const n = 120;
    for (var seed = 0; seed < n; seed++) {
      final home = seed.isEven;
      final strong = _even('s', 85), weak = _even('w', 76);
      final r = play(home ? strong : weak, home ? weak : strong, seed);
      final winner = r.winner;
      points += winner == null
          ? .5
          : (winner == Side.home) == home
          ? 1
          : 0;
    }
    printOnFailure('points ${points / n}');
    expect(points / n, greaterThan(.65));
  });
}

/// A team whose players are as good at everything as their overall says.
TeamPlan _even(String prefix, int overall) {
  final plan = team(prefix);
  return change(
    plan,
    lineup: [
      for (final c in plan.lineup)
        PlayerCard(
          id: c.id,
          name: c.name,
          position: c.position,
          style: c.style,
          tier: c.tier,
          overall: overall,
          def: overall,
          atk: overall,
          pas: overall,
        ),
    ],
  );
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
  final winner = result.winner!;
  expect(goals[winner], greaterThan(goals[winner.other]!));
}
