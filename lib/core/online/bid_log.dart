import '../draft/auction_engine.dart';
import '../draft/auction_state.dart';
import '../models/side.dart';

/// The bidding rules between two phones. The database rules allow the same
/// time for a bid on its way.
const onlineEngine = AuctionEngine(lateMs: 1000);

/// One bid as it is kept in an online room. [at] is the server's time.
class LoggedBid {
  const LoggedBid({
    required this.card,
    required this.index,
    required this.side,
    required this.amount,
    required this.at,
  });

  final int card;

  /// The place among the bids for [card], from 0.
  final int index;
  final Side side;
  final int amount;
  final int at;
}

/// Plays a draft from its first state and everything that was bid.
///
/// An online room only stores the bids. Both phones work out the same draft
/// from them, and a bid that breaks the rules counts on neither.
AuctionState replayBids(AuctionState start, Iterable<LoggedBid> bids, int now) {
  const engine = onlineEngine;
  final ordered = [...bids]
    ..sort((a, b) => a.card != b.card ? a.card - b.card : a.index - b.index);
  var state = start;
  for (final bid in ordered) {
    final before = engine.tick(state, bid.at);
    if (before.cardIndex == bid.card &&
        engine.check(before, bid.side, bid.amount, bid.at) == null) {
      state = engine.bid(before, bid.side, bid.amount, bid.at);
    }
  }
  return engine.tick(state, now);
}
