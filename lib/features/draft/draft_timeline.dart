import '../../core/draft/auction_engine.dart';
import '../../core/draft/auction_state.dart';

/// Where every animation of the table stands at one moment.
///
/// Everything is worked out from the room state and the shared clock. Nothing
/// is started, finished or closed by a player, so two phones in the same room
/// always show the same moment.
class DraftTimeline {
  DraftTimeline(this.state, int now)
    : elapsedMs = _lengthOf(state) - (state.deadline - now);

  static const flipMs = 420;
  static const coinsMs = 420;
  static const stampMs = 260;
  static const flightStartMs = 1000;
  static const flightMs = 600;

  final AuctionState state;

  /// Time since the current phase began, or since the last bid.
  final int elapsedMs;

  static int _lengthOf(AuctionState state) => switch (state.phase) {
    AuctionPhase.opening => AuctionEngine.openingMs,
    AuctionPhase.bidding => AuctionEngine.biddingMs,
    AuctionPhase.sold ||
    AuctionPhase.finished => AuctionEngine.soldPauseMs(state),
  };

  double _progress(int start, int length) =>
      ((elapsedMs - start) / length).clamp(0, 1).toDouble();

  /// 0 while the new card lies face down, 1 once it is face up.
  double get flip =>
      state.phase == AuctionPhase.opening ? _progress(0, flipMs) : 1;

  /// 0 to 1 while the coins of the last bid fly to the card.
  double get coins =>
      state.phase == AuctionPhase.bidding && state.leader != null
      ? _progress(0, coinsMs)
      : 1;

  /// 0 to 1 while the sold stamp lands; 0 before the sale.
  double get stamp =>
      state.phase == AuctionPhase.sold ? _progress(0, stampMs) : 0;

  /// How far the pick at [index] has moved to its team: 0 table, 1 squad.
  double flight(int index) {
    if (state.phase == AuctionPhase.finished || index < state.cardIndex) {
      return 1;
    }
    if (state.phase != AuctionPhase.sold || index >= state.picks.length) {
      return 0;
    }
    final dealt = index - state.cardIndex;
    if (dealt == 0) return _progress(flightStartMs, flightMs);
    return _progress(
      flightStartMs + flightMs + (dealt - 1) * AuctionEngine.dealMs,
      AuctionEngine.dealMs + 100,
    );
  }
}
