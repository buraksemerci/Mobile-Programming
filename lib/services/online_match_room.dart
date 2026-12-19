import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/draft/auction_engine.dart';
import '../core/draft/auction_state.dart';
import '../core/draft/player_pool.dart';
import '../core/models/club.dart';
import '../core/models/player_card.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/online/bid_log.dart';
import '../core/sim/match_result.dart';
import '../core/sim/match_simulator.dart';
import 'match_room.dart';
import 'room_link.dart';

/// A match against another phone.
class OnlineMatchRoom implements MatchRoom {
  OnlineMatchRoom(this._link, {required List<PlayerCard> players})
    : _start = _engine.start(
        generatePool(players, _link.info.seed),
        Side.values[Random(_link.info.seed).nextInt(2)],
        _link.info.startsAt,
      ) {
    _state = ValueNotifier(_start);
    _bidsChanged = _link.bids.listen(_onBids);
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    _link.walkover.then((winner) {
      if (!_isDisposed) _walkover.value = winner;
    });
  }

  static const _engine = AuctionEngine();

  /// How long a card waits after the last second for a bid that was made in
  /// time but is still on its way.
  static const graceMs = 350;

  final RoomLink _link;
  final AuctionState _start;
  late final ValueNotifier<AuctionState> _state;
  late final StreamSubscription<List<LoggedBid>> _bidsChanged;
  late final Timer _timer;
  final _walkover = ValueNotifier<Side?>(null);
  List<LoggedBid> _bids = const [];
  bool _isDisposed = false;

  @override
  Side get mySide => _link.info.mySide;

  @override
  Map<Side, Club> get clubs => _link.info.clubs;

  @override
  bool get canLeave => false;

  @override
  ValueListenable<AuctionState> get state => _state;

  @override
  ValueListenable<Side?> get walkover => _walkover;

  @override
  int now() => _link.now();

  @override
  Future<void> placeBid(int amount) async {
    final state = _state.value;
    if (_engine.check(state, mySide, amount, now()) != null) return;
    final card = state.cardIndex;
    await _link.sendBid(
      card: card,
      index: _bids.where((bid) => bid.card == card).length,
      amount: amount,
    );
  }

  @override
  Future<MatchResult> submitPlan(TeamPlan plan) async {
    await _link.sendPlan(plan);
    final plans = await _link.plans;
    return const MatchSimulator().simulate(
      plans[Side.home]!,
      plans[Side.away]!,
      _link.info.seed,
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer.cancel();
    _bidsChanged.cancel();
    _link.close();
    _state.dispose();
    _walkover.dispose();
  }

  void _onBids(List<LoggedBid> bids) {
    _bids = bids;
    // From the start, so a bid that arrived late can still change a sale.
    _state.value = replayBids(_start, bids, _tickTime(_state.value));
  }

  void _tick() {
    final next = _engine.tick(_state.value, _tickTime(_state.value));
    if (!identical(next, _state.value)) _state.value = next;
  }

  /// The present, held back for a moment while a sale may still change.
  int _tickTime(AuctionState state) {
    final time = now();
    final isLastMoment =
        state.phase == AuctionPhase.bidding &&
        time >= state.deadline &&
        time < state.deadline + graceMs;
    return isLastMoment ? state.deadline - 1 : time;
  }
}
