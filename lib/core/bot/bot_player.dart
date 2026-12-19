import 'dart:math';

import '../draft/auction_engine.dart';
import '../draft/auction_state.dart';
import '../models/keeper_boost.dart';
import '../models/player_card.dart';
import '../models/side.dart';
import '../models/tactic.dart';
import '../models/team_plan.dart';
import '../sim/team_score.dart';

/// A computer opponent for practice and for when the connection fails. It only
/// uses what a human could see: the open card, coins and both squads.
class BotPlayer {
  BotPlayer(this.side, {Random? random}) : _random = random ?? Random();

  final Side side;
  final Random _random;

  int _limitIndex = -1;
  int _limit = 0;

  /// The next bid, or null to let the card go.
  int? decideBid(AuctionState state) {
    if (state.leader == side) return null;
    if (_limitIndex != state.cardIndex) {
      _limitIndex = state.cardIndex;
      _limit = _valueOf(state);
    }
    // With no bids yet the opener gets the card free, so it can wait.
    final isFreeForBot = state.leader == null && state.opener == side;
    if (isFreeForBot && state.coins[side.other] == 0) return null;

    final next = state.bid + 1;
    if (next > _limit) return null;
    final jump = _limit - next >= 4 && _random.nextInt(3) == 0 ? 2 : 0;
    return next + jump;
  }

  /// The most the bot pays for the open card.
  int _valueOf(AuctionState state) {
    final card = state.card;
    final squad = state.squad(side);
    final coins = state.coins[side]!;
    final placesLeft = AuctionEngine.squadSize - squad.length;

    final base = switch (card.tier) {
      CardTier.gold => 9 + (card.overall - 85) * 0.6,
      CardTier.silver => 4 + (card.overall - 75) * 0.4,
      CardTier.bronze => 1 + (card.overall - 65) * 0.15,
    };
    final sameLine = squad
        .where((c) => c.position.line == card.position.line)
        .length;
    final need = sameLine >= 3 ? 0.6 : 1.0;

    // Spend more freely when there is plenty left per open place.
    final wealth = (coins / placesLeft / 5).clamp(0.5, 1.8);
    final mood = 0.8 + _random.nextDouble() * 0.4;
    return (base * need * wealth * mood).round().clamp(0, coins);
  }

  TeamPlan makePlan(AuctionState state) {
    final boosts = [
      for (final boost in keeperBoosts)
        if (boost.isUnlocked(matches: 0, wins: 0)) boost.id,
    ]..shuffle(_random);
    return bestPlan(
      state.squad(side),
      tactic: Tactic.values[_random.nextInt(Tactic.values.length)],
      boostIds: boosts.take(KeeperBoost.equippedCount).toList(),
    );
  }
}
