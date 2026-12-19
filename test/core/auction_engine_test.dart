import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/auction_engine.dart';
import 'package:football_blind_draft/core/draft/auction_state.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/side.dart';

void main() {
  const engine = AuctionEngine();
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );
  AuctionState start() => engine.start(generatePool(players, 1), Side.home, 0);

  test('only the opener may bid in the first 3 seconds', () {
    final state = start();
    expect(engine.check(state, Side.away, 1, 2999), BidError.openerOnly);
    expect(engine.check(state, Side.home, 1, 2999), isNull);
    expect(engine.check(state, Side.away, 1, 3000), isNull);
    expect(engine.check(state, Side.home, 1, 3000), isNull);
  });

  test('a bid restarts the 5 second window', () {
    var state = engine.bid(start(), Side.home, 5, 1000);
    expect(state.deadline, 6000);
    state = engine.bid(state, Side.away, 6, 5999);
    expect(state.deadline, 10999);
    expect(engine.check(state, Side.home, 7, 10999), BidError.tooLate);
  });

  test('rejects double, low and unaffordable bids', () {
    final state = engine.bid(start(), Side.home, 5, 0);
    expect(engine.check(state, Side.home, 6, 1), BidError.alreadyLeading);
    expect(engine.check(state, Side.away, 5, 1), BidError.tooLow);
    expect(engine.check(state, Side.away, 31, 1), BidError.notEnoughCoins);
    expect(engine.check(state, Side.away, 30, 1), isNull);
    expect(() => engine.bid(state, Side.home, 6, 1), throwsStateError);
  });

  test('the winner pays and the other side opens the next card', () {
    var state = engine.bid(start(), Side.away, 4, 3500);
    state = engine.tick(state, 8500);
    expect(state.phase, AuctionPhase.sold);
    expect(state.picks.single.side, Side.away);
    expect(state.coins, {Side.home: 30, Side.away: 26});
    expect(engine.check(state, Side.home, 9, 8600), BidError.notOpen);
    state = engine.tick(state, 11000);
    expect(state.phase, AuctionPhase.opening);
    expect(state.opener, Side.away);
    expect((state.cardIndex, state.bid, state.leader), (1, 0, null));
  });

  test('a card without bids goes free to the opener', () {
    final state = engine.tick(start(), 8000);
    expect(state.picks.single.side, Side.home);
    expect(state.picks.single.price, 0);
  });

  test('passing shortens the wait', () {
    var state = engine.pass(start(), Side.home, 500);
    expect(state.phase, AuctionPhase.bidding);
    expect(engine.pass(state, Side.away, 600).picks.single.side, Side.home);
    state = engine.bid(state, Side.away, 1, 700);
    expect(engine.pass(state, Side.away, 800).phase, AuctionPhase.bidding);
    expect(engine.pass(state, Side.home, 800).picks.single.side, Side.away);
  });

  test('when one squad is full the rest go to the other side', () {
    var state = start();
    var now = 0;
    for (var i = 0; i < 6; i++) {
      now = state.deadline;
      state = engine.bid(state, Side.home, 1, now);
      state = engine.pass(state, Side.away, now);
      if (i < 5) state = engine.tick(state, state.deadline);
    }
    expect(state.squad(Side.home), hasLength(6));
    expect(state.squad(Side.away), hasLength(6));
    expect(state.picks.where((p) => p.auto), hasLength(6));
    expect(state.coins[Side.home], 24);
    expect(engine.tick(state, state.deadline).phase, AuctionPhase.finished);
  });

  test('an abandoned draft still finishes with two full squads', () {
    final state = engine.tick(start(), 1000000);
    expect(state.phase, AuctionPhase.finished);
    expect(state.squad(Side.home), hasLength(6));
    expect(state.squad(Side.away), hasLength(6));
  });

  test('state survives a JSON round trip', () {
    final state = engine.tick(engine.bid(start(), Side.home, 3, 0), 9000);
    final json = jsonEncode(state.toJson());
    final copy = AuctionState.fromJson(
      jsonDecode(json) as Map<String, dynamic>,
    );
    expect(jsonEncode(copy.toJson()), json);
  });
}
