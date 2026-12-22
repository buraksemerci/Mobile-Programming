import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/auction_engine.dart';
import 'package:football_blind_draft/core/draft/auction_state.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/online/bid_log.dart';

void main() {
  final start = const AuctionEngine().start(
    generatePool(
      parsePlayers(File('assets/data/players.json').readAsStringSync()),
      1,
    ),
    Side.home,
    0,
  );
  LoggedBid bid(int index, Side side, int amount, int at, {int card = 0}) =>
      LoggedBid(card: card, index: index, side: side, amount: amount, at: at);

  test('the order in which bids arrive does not matter', () {
    final bids = [
      bid(0, Side.home, 1, 1000),
      bid(1, Side.away, 2, 3000),
      bid(2, Side.home, 7, 6000),
    ];
    final a = replayBids(start, bids, 12000);
    final b = replayBids(start, bids.reversed, 12000);
    expect(jsonEncode(a), jsonEncode(b));
    expect(a.currentPick!.side, Side.home);
    expect(a.currentPick!.price, 7);
  });

  test('a bid that was on its way at the last second still counts', () {
    final first = bid(0, Side.home, 1, 1000);
    // The window ends at 5000; until 6000 nothing is sold yet.
    final waiting = replayBids(start, [first], 5900);
    expect(waiting.phase, AuctionPhase.bidding);
    final late = replayBids(start, [first, bid(1, Side.away, 2, 5900)], 5950);
    expect(late.leader, Side.away);
    expect(late.deadline, 5900 + 4000);

    expect(replayBids(start, [first], 6000).currentPick!.side, Side.home);
    final tooLate = replayBids(start, [
      first,
      bid(1, Side.away, 2, 6000),
    ], 6100);
    expect(tooLate.currentPick!.side, Side.home);
  });

  test('bids against the rules count for nobody', () {
    final state = replayBids(start, [
      bid(0, Side.away, 3, 500), // not the opener
      bid(1, Side.home, 2, 1000),
      bid(2, Side.home, 4, 1500), // outbids himself
      bid(3, Side.away, 99, 2000), // more than he has
      bid(4, Side.away, 3, 8000), // too late
    ], 5999);
    expect((state.leader, state.bid), (Side.home, 2));
  });
}
