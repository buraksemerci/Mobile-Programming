import 'package:flutter/foundation.dart';

import '../core/draft/auction_state.dart';
import '../core/models/club.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/sim/match_result.dart';

/// A live match between two players, from the first card to the result. The
/// screens only know this interface, so the opponent can be the bot or another
/// phone.
abstract interface class MatchRoom {
  Side get mySide;

  Map<Side, Club> get clubs;

  /// Whether a player may walk out. Not while another person is playing.
  bool get canLeave;

  ValueListenable<AuctionState> get state;

  /// The shared clock that [AuctionState.deadline] is measured on.
  int now();

  /// Bids for [mySide]. A bid the rules do not allow is ignored.
  Future<void> placeBid(int amount);

  /// Locks in the plan of [mySide]. Completes when both plans are in, with the
  /// first half.
  Future<MatchResult> submitPlan(TeamPlan plan);

  /// The same at half time. Completes with the whole match.
  Future<MatchResult> submitHalfTimePlan(TeamPlan plan);

  /// When the first of both plans was locked; the other one has to hurry from
  /// then on.
  ValueListenable<int?> get firstPlanAt;

  /// The winner once the other player has stayed away for too long.
  ValueListenable<Side?> get walkover;

  void dispose();
}

/// For rooms in which nobody waits for a plan.
const ValueListenable<int?> neverPlanned = AlwaysStoppedValue(null);

/// For rooms that nobody can stay away from.
const ValueListenable<Side?> neverWalkover = AlwaysStoppedValue(null);

/// A value that never changes.
class AlwaysStoppedValue<T> implements ValueListenable<T> {
  const AlwaysStoppedValue(this.value);

  @override
  final T value;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
