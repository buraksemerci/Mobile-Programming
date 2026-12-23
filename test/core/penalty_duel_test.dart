import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/models/team_plan.dart';
import 'package:football_blind_draft/core/sim/penalty_duel.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  Map<Side, TeamPlan> plans(int seed) {
    final pool = generatePool(players, seed);
    return {
      Side.home: bestPlan([for (var i = 0; i < pool.length; i += 2) pool[i]]),
      Side.away: bestPlan([for (var i = 1; i < pool.length; i += 2) pool[i]]),
    };
  }

  test('a zone seen from the goal line is the other way round', () {
    for (final zone in PenaltyZone.values) {
      expect(zone.mirrored.mirrored, zone);
      expect(zone.mirrored.x, -zone.x);
      expect(zone.mirrored.isHigh, zone.isHigh);
    }
  });

  test('a keeper on the wrong side never saves', () {
    final both = plans(1);
    final taker = both[Side.home]!.lineup.first;
    for (final shot in PenaltyZone.values) {
      for (final dive in PenaltyZone.values) {
        final chance = PenaltyDuel.saveChance(
          taker,
          both[Side.away]!,
          shot,
          dive,
        );
        expect(chance == 0, shot.x != dive.x);
        if (shot == dive) expect(chance, greaterThan(.7));
      }
    }
  });

  test('the same seed and choices give the same kicks on both phones', () {
    final random = Random(3);
    final a = PenaltyDuel(plans(2), 99), b = PenaltyDuel(plans(2), 99);
    while (!a.isOver) {
      final shot = PenaltyZone.values[random.nextInt(6)];
      final dive = PenaltyZone.values[random.nextInt(6)];
      final x = a.play(shot: shot, dive: dive);
      final y = b.play(shot: shot, dive: dive);
      expect((x.side, x.playerId, x.scored), (y.side, y.playerId, y.scored));
    }
    expect(b.isOver, isTrue);
    expect(a.winner, b.winner);
  });

  test('every series ends with a winner, about three in four go in', () {
    final random = Random(1);
    var kicks = 0, goals = 0, wide = 0, mine = 0;
    const series = 3000;
    final squads = [for (var seed = 0; seed < 20; seed++) plans(seed)];
    for (var seed = 0; seed < series; seed++) {
      final duel = PenaltyDuel(squads[seed % squads.length], seed);
      final bot = PenaltyBot(random);
      while (!duel.isOver) {
        final isDecisive = duel.isDecisive;
        final isMine = duel.side == Side.home;
        final me = PenaltyZone.values[random.nextInt(6)];
        final kick = isMine
            ? duel.play(shot: me, dive: bot.answer(me, isMyShot: true))
            : duel.play(shot: bot.shoot(), dive: me);
        if (duel.isOver) expect(isDecisive, isTrue);
        kicks++;
        if (kick.scored) goals++;
        if (kick.isWide) wide++;
      }
      expect(duel.kicks.length, inInclusiveRange(6, 60));
      if (duel.winner == Side.home) mine++;
    }
    printOnFailure('$goals of $kicks, $wide wide, $mine of $series won');
    expect(goals / kicks, inInclusiveRange(.68, .82));
    expect(wide / kicks, lessThan(.1));
    expect(mine / series, inInclusiveRange(.4, .6));
  });
}
