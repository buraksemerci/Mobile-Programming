import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/auction_engine.dart';
import 'package:football_blind_draft/core/draft/auction_state.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/features/draft/draft_timeline.dart';

void main() {
  const engine = AuctionEngine();
  final pool = generatePool(
    parsePlayers(File('assets/data/players.json').readAsStringSync()),
    1,
  );

  test('a card turns over when it opens', () {
    final state = engine.start(pool, Side.home, 0);
    expect(DraftTimeline(state, 0).flip, 0);
    expect(DraftTimeline(state, DraftTimeline.flipMs).flip, 1);
  });

  test('a sold card reaches its team before the next one opens', () {
    final bid = engine.bid(engine.start(pool, Side.home, 0), Side.home, 3, 0);
    final sold = engine.tick(bid, bid.deadline);
    expect(DraftTimeline(sold, bid.deadline).flight(0), 0);
    expect(DraftTimeline(sold, sold.deadline - 1).flight(0), 1);
    expect(DraftTimeline(sold, sold.deadline - 1).flight(1), 0);
  });

  test('once a squad is full the rest are dealt one by one', () {
    var state = engine.start(pool, Side.home, 0);
    while (!state.picks.any((pick) => pick.auto)) {
      if (state.phase == AuctionPhase.bidding && state.leader == null) {
        state = engine.bid(state, Side.home, 1, state.deadline - 1);
      }
      state = engine.tick(state, state.deadline);
    }
    expect(state.picks, hasLength(12));
    final start = state.deadline - AuctionEngine.soldPauseMs(state);
    var landed = 0;
    for (var now = start; now < state.deadline; now += 10) {
      final timeline = DraftTimeline(state, now);
      final count = [
        for (var i = 0; i < 12; i++)
          if (timeline.flight(i) == 1) i,
      ].length;
      expect(count - landed, inInclusiveRange(0, now == start ? 11 : 1));
      landed = count;
    }
    expect(landed, 12);
  });
}
