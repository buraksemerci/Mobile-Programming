import 'dart:math';

import '../draft/auction_state.dart';
import '../models/keeper_boost.dart';
import '../models/side.dart';
import '../models/team_plan.dart';
import '../sim/match_result.dart';
import '../sim/team_score.dart';

/// A computer opponent for practice and for when the connection fails. It only
/// uses what a human could see: the open card, coins and both squads.
class BotPlayer {
  BotPlayer(this.side, {Random? random}) : _random = random ?? Random();

  final Side side;
  final Random _random;

  /// What a card is usually worth; only better ones are paid for.
  static const _usualOverall = 78;

  int _cardIndex = -1;

  /// How much the bot fancies the open card, so it is not always right.
  double _mood = 1;

  /// Whether it bids on its own card at once instead of hoping for a free one.
  bool _opens = false;

  /// The next bid, or null to let the card go.
  int? decideBid(AuctionState state) {
    if (state.leader == side) return null;
    if (_cardIndex != state.cardIndex) {
      _cardIndex = state.cardIndex;
      _mood = 0.7 + _random.nextDouble() * 0.6;
      _opens = _random.nextInt(5) < 3;
    }
    // With no bids yet the opener gets the card free, so it can wait.
    final isFreeForBot = state.leader == null && state.opener == side;
    if (isFreeForBot && (!_opens || state.coins[side.other] == 0)) return null;

    final limit = _valueOf(state);
    final next = state.bid + 1;
    if (next > limit) return null;
    final jump = limit - next >= 4 && _random.nextInt(3) == 0 ? 2 : 0;
    return next + jump;
  }

  /// The most the bot pays for the open card: more for a better one, with the
  /// coins spread over the good cards that may still come.
  int _valueOf(AuctionState state) {
    final gain = state.card.overall - _usualOverall;
    if (gain <= 0) return 0;
    final coins = state.coins[side]!;
    final placesLeft = state.squadSize - state.squad(side).length;
    final cardsLeft = state.pool.length - state.cardIndex;
    // About half of the cards are worth paying for.
    final wanted = max(1, min(placesLeft, (cardsLeft / 2).ceil()));
    final value = max(1, (coins / wanted * gain / 6).round());
    return (value * _mood).round().clamp(0, coins);
  }

  TeamPlan makePlan(AuctionState state) {
    final boosts = [
      for (final boost in keeperBoosts)
        if (boost.isUnlocked(matches: 0, wins: 0)) boost.id,
    ]..shuffle(_random);
    return bestPlan(
      state.squad(side),
      boostIds: boosts.take(KeeperBoost.equippedCount).toList(),
    );
  }

  /// Takes tired players off, and risks everything when it is far behind.
  TeamPlan makeHalfTimePlan(
    AuctionState state,
    TeamPlan firstHalf,
    MatchResult score,
  ) => bestPlan(
    state.squad(side),
    boostIds: firstHalf.boostIds,
    tired: {
      for (final card in state.squad(side))
        card: tiredPoints(score.strength[card.id] ?? 1),
    },
    isAllOut: score.goals(side.other) - score.goals(side) >= 2,
  );
}
