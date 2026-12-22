import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/bot/bot_player.dart';
import 'package:football_blind_draft/core/draft/auction_engine.dart';
import 'package:football_blind_draft/core/draft/auction_state.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_run.dart';

void main() {
  const engine = AuctionEngine();
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  test('two bots play 100 full games without breaking a rule', () {
    var spent = 0;
    for (var seed = 0; seed < 100; seed++) {
      final bots = {
        for (final side in Side.values)
          side: BotPlayer(side, random: Random(seed * 2 + side.index)),
      };
      var now = 0;
      var state = engine.start(generatePool(players, seed), Side.home, now);
      while (state.phase != AuctionPhase.finished) {
        var didBid = false;
        for (final side in Side.values) {
          if (engine.check(state, side, state.bid + 1, now) != null) continue;
          final amount = bots[side]!.decideBid(state);
          if (amount == null) continue;
          state = engine.bid(state, side, amount, now);
          didBid = true;
        }
        if (!didBid) {
          now = state.deadline;
          state = engine.tick(state, now);
        }
      }
      for (final side in Side.values) {
        expect(state.squad(side), hasLength(8));
        expect(state.coins[side], greaterThanOrEqualTo(0));
        spent += 30 - state.coins[side]!;
      }
      final plans = {
        for (final side in Side.values) side: bots[side]!.makePlan(state),
      };
      final run = MatchRun(plans, seed);
      final firstHalf = run.firstHalf();
      final after = {
        for (final side in Side.values)
          side: bots[side]!.makeHalfTimePlan(state, plans[side]!, firstHalf),
      };
      for (final side in Side.values) {
        expect(state.squad(side), containsAll(after[side]!.lineup));
        final isFarBehind =
            firstHalf.goals(side.other) - firstHalf.goals(side) >= 2;
        expect(after[side]!.isAllOut, isFarBehind);
      }
      run.secondHalf(after);
    }
    printOnFailure('average spent: ${spent / 200}');
    expect(spent / 200, inInclusiveRange(10, 30));
  });

  test('never bidding against the bot leaves the weaker squad', () {
    var gap = 0.0;
    const drafts = 200;
    for (var seed = 0; seed < drafts; seed++) {
      final bot = BotPlayer(Side.away, random: Random(seed));
      var now = 0;
      var state = engine.start(
        generatePool(players, seed),
        Side.values[seed % 2],
        now,
      );
      while (state.phase != AuctionPhase.finished) {
        final amount =
            engine.check(state, Side.away, state.bid + 1, now) == null
            ? bot.decideBid(state)
            : null;
        if (amount != null) {
          state = engine.bid(state, Side.away, amount, now);
        } else {
          now = state.deadline;
          state = engine.tick(state, now);
        }
      }
      double average(Side side) =>
          state.squad(side).fold(0, (sum, card) => sum + card.overall) / 8;
      gap += average(Side.away) - average(Side.home);
    }
    printOnFailure('average lead of the bot: ${gap / drafts}');
    expect(gap / drafts, greaterThan(2));
  });
}
