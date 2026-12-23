import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/core/sim/match_run.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';
import 'package:football_blind_draft/features/match/match_screen.dart';
import 'package:football_blind_draft/features/match/penalty_kicks.dart';
import 'package:football_blind_draft/features/match/penalty_shootout.dart';

import '../test_app.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  test('the keeper goes where the ball goes only for a save', () {
    for (final (i, card) in players.take(60).indexed) {
      for (final scored in [true, false]) {
        final plan = PenaltyKickPlan.of(
          PenaltyKick(Side.home, card.id, scored: scored),
          i,
        );
        expect(plan.keeperX == plan.ballX, !scored, reason: card.id);
      }
    }
  });

  test('each kick counts when its ball arrives', () {
    const first = PenaltyClock.leadMs + PenaltyClock.arrivesAt;
    expect(PenaltyClock.decided(first - 1, 10), 0);
    expect(PenaltyClock.decided(first, 10), 1);
    expect(PenaltyClock.decided(first + PenaltyClock.kickMs - 1, 10), 1);
    expect(PenaltyClock.decided(first + PenaltyClock.kickMs, 10), 2);
    expect(PenaltyClock.decided(1e9, 10), 10);
    expect(PenaltyClock.at(1e9, 10).$1, 9);
  });

  // A final that the engine really takes to penalties.
  late final MatchResult shootout = () {
    for (var seed = 0; ; seed++) {
      final pool = generatePool(players, seed, isFinal: true);
      final squads = {
        Side.home: [for (var i = 0; i < pool.length; i += 2) pool[i]],
        Side.away: [for (var i = 1; i < pool.length; i += 2) pool[i]],
      };
      final plans = {
        for (final side in Side.values) side: bestPlan(squads[side]!),
      };
      final run = MatchRun(plans, seed, isFinal: true)..firstHalf();
      final result = run.secondHalf(plans);
      if (result.penalties.isNotEmpty) return result;
    }
  }();

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('a final goes through every penalty on a $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final result = shootout;
      var isOver = false;
      await tester.pumpWidget(
        testApp(
          MatchScreen(
            clubs: {
              Side.home: Club(
                name: 'Kuzey Boğaz SK',
                code: 'KBS',
                crest: starterCrests.first,
              ),
              Side.away: botClubs.first,
            },
            me: Side.home,
            result: result,
            players: {for (final card in players) card.id: card},
            onOver: () => isOver = true,
            from: 1,
          ),
        ),
      );
      var steps = 0;
      while (!isOver) {
        expect(steps++, lessThan(20000), reason: 'the match never ends');
        await tester.pump(const Duration(milliseconds: 100));
      }
      final scene = tester.widget<PenaltyShootout>(
        find.byType(PenaltyShootout),
      );
      final kicks = result.penalties.length;
      expect(PenaltyClock.decided(scene.ms, kicks), kicks);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
