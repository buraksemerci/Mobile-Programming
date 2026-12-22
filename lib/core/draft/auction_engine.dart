import '../models/formation.dart';
import '../models/player_card.dart';
import '../models/side.dart';
import 'auction_state.dart';

enum BidError {
  notOpen('Bidding is closed'),
  tooLate('Time is up'),
  openerOnly('Your opponent opens this card'),
  alreadyLeading('You already lead'),
  tooLow('Bid higher'),
  notEnoughCoins('Not enough coins');

  const BidError(this.message);
  final String message;
}

/// The bidding rules as pure functions: state and time in, new state out.
/// The caller supplies the clock, so the rules run the same in tests, against
/// the bot and online.
class AuctionEngine {
  const AuctionEngine({this.lateMs = 0});

  /// How long after the last second a bid still counts. Online a bid needs
  /// time to reach the server; the buttons close on time all the same.
  final int lateMs;

  static const startCoins = 30;
  static const openingMs = 2000;
  static const biddingMs = 4000;

  /// Pause after a sale, in which the card moves to its new team.
  static const soldMs = 1600;

  /// Extra pause for each card dealt to the other side once a squad is full.
  static const dealMs = 350;

  /// Length of the pause for the sale in [state].
  static int soldPauseMs(AuctionState state) =>
      soldMs + dealMs * state.picks.where((pick) => pick.auto).length;

  AuctionState start(List<PlayerCard> pool, Side firstOpener, int now) {
    if (pool.length.isOdd || pool.length < 2 * Formation.teamSize) {
      throw ArgumentError('A draft needs two full teams');
    }
    return AuctionState(
      pool: List.unmodifiable(pool),
      cardIndex: 0,
      opener: firstOpener,
      phase: AuctionPhase.opening,
      deadline: now + openingMs,
      coins: const {Side.home: startCoins, Side.away: startCoins},
    );
  }

  /// Why [side] cannot bid [amount] right now, or null when it can.
  BidError? check(AuctionState state, Side side, int amount, int now) {
    if (state.phase != AuctionPhase.opening &&
        state.phase != AuctionPhase.bidding) {
      return BidError.notOpen;
    }
    if (state.phase == AuctionPhase.opening && side != state.opener) {
      // The opening window may be over before anyone has called tick.
      if (now < state.deadline) return BidError.openerOnly;
      return check(tick(state, now), side, amount, now);
    }
    if (now >= _closesAt(state) + lateMs) return BidError.tooLate;
    if (state.leader == side) return BidError.alreadyLeading;
    if (amount <= state.bid) return BidError.tooLow;
    if (amount > state.coins[side]!) return BidError.notEnoughCoins;
    return null;
  }

  /// Returns the state after the bid; an invalid bid throws [StateError].
  AuctionState bid(AuctionState state, Side side, int amount, int now) {
    final error = check(state, side, amount, now);
    if (error != null) throw StateError(error.message);
    return state.copyWith(
      phase: AuctionPhase.bidding,
      deadline: now + biddingMs,
      leader: () => side,
      bid: amount,
      passed: const {},
    );
  }

  /// Gives up the current card. Passing while leading changes nothing.
  AuctionState pass(AuctionState state, Side side, int now) {
    final current = tick(state, now);
    if (current.leader == side) return current;
    switch (current.phase) {
      case AuctionPhase.opening:
        if (side != current.opener) return current;
        return current.copyWith(
          phase: AuctionPhase.bidding,
          deadline: now + biddingMs,
          passed: {side},
        );
      case AuctionPhase.bidding:
        final passed = {...current.passed, side};
        final done = current.leader != null || passed.length == 2;
        return done ? _sell(current, now) : current.copyWith(passed: passed);
      case AuctionPhase.sold:
      case AuctionPhase.finished:
        return current;
    }
  }

  /// Applies every deadline that has passed. Calling it twice with the same
  /// time is harmless, so both phones may do it.
  AuctionState tick(AuctionState state, int now) {
    var current = state;
    while (current.phase != AuctionPhase.finished && now >= _endOf(current)) {
      current = switch (current.phase) {
        AuctionPhase.opening => current.copyWith(
          phase: AuctionPhase.bidding,
          deadline: current.deadline + biddingMs,
        ),
        AuctionPhase.bidding => _sell(current, _endOf(current)),
        AuctionPhase.sold => _next(current, current.deadline),
        AuctionPhase.finished => current,
      };
    }
    return current;
  }

  /// When the current phase is over, with the time left for late bids.
  int _endOf(AuctionState state) => state.phase == AuctionPhase.bidding
      ? state.deadline + lateMs
      : state.deadline;

  /// In the opening window the opener may still bid until the window that
  /// follows it ends.
  int _closesAt(AuctionState state) => state.phase == AuctionPhase.opening
      ? state.deadline + biddingMs
      : state.deadline;

  AuctionState _sell(AuctionState state, int now) {
    final winner = state.leader ?? state.opener;
    final picks = [
      ...state.picks,
      DraftPick(card: state.card, side: winner, price: state.bid),
    ];
    final isFull =
        picks.where((p) => p.side == winner).length == state.squadSize;
    if (isFull) {
      picks.addAll([
        for (final card in state.pool.skip(state.cardIndex + 1))
          DraftPick(card: card, side: winner.other, price: 0, auto: true),
      ]);
    }
    final sold = state.copyWith(
      phase: AuctionPhase.sold,
      coins: {
        winner: state.coins[winner]! - state.bid,
        winner.other: state.coins[winner.other]!,
      },
      picks: picks,
    );
    return sold.copyWith(deadline: now + soldPauseMs(sold));
  }

  AuctionState _next(AuctionState state, int now) {
    if (state.picks.length == state.pool.length) {
      return state.copyWith(phase: AuctionPhase.finished);
    }
    return state.copyWith(
      cardIndex: state.cardIndex + 1,
      opener: state.opener.other,
      phase: AuctionPhase.opening,
      deadline: now + openingMs,
      leader: () => null,
      bid: 0,
      passed: const {},
    );
  }
}
