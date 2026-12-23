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
import '../core/sim/match_run.dart';
import '../core/sim/penalty_duel.dart';
import 'match_room.dart';
import 'room_link.dart';

/// A match against another phone.
class OnlineMatchRoom implements MatchRoom {
  OnlineMatchRoom(this._link, {required List<PlayerCard> players})
    : _start = _engine.start(
        generatePool(players, _link.info.seed, isFinal: _link.info.isFinal),
        Side.values[Random(_link.info.seed).nextInt(2)],
        _link.info.startsAt,
      ) {
    _state = ValueNotifier(_start);
    _bidsChanged = _link.bids.listen(_onBids);
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    _link.firstPlanAt.then((time) {
      if (!_isDisposed) _firstPlanAt.value = time;
    });
    _link.walkover.then((winner) {
      if (!_isDisposed) _walkover.value = winner;
    });
  }

  static const _engine = onlineEngine;

  /// The rules as the player sees them: no bids after the last second.
  static const _onTime = AuctionEngine();

  final RoomLink _link;
  final AuctionState _start;
  late final ValueNotifier<AuctionState> _state;
  late final StreamSubscription<List<LoggedBid>> _bidsChanged;
  late final Timer _timer;
  final _firstPlanAt = ValueNotifier<int?>(null);
  final _walkover = ValueNotifier<Side?>(null);
  List<LoggedBid> _bids = const [];
  late final MatchRun _run;
  PenaltyDuel? _duel;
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
  ValueListenable<int?> get firstPlanAt => _firstPlanAt;

  @override
  ValueListenable<Side?> get walkover => _walkover;

  @override
  int now() => _link.now();

  @override
  Future<void> placeBid(int amount) async {
    final card = _state.value.cardIndex;
    if (_onTime.check(_state.value, mySide, amount, now()) != null) return;
    // When the rival was a moment faster my bid is refused. It goes out again
    // as long as it is still the higher one.
    for (var attempt = 0; attempt < 3 && !_isDisposed; attempt++) {
      final state = _state.value;
      if (state.cardIndex != card ||
          _engine.check(state, mySide, amount, now()) != null) {
        return;
      }
      final isTaken = await _link.sendBid(
        card: card,
        index: _bids.where((bid) => bid.card == card).length,
        amount: amount,
      );
      if (isTaken) return;
    }
  }

  @override
  Future<MatchResult> submitPlan(TeamPlan plan) async {
    await _link.sendPlan(MatchHalf.first, plan);
    _run = MatchRun(
      await _link.plans(MatchHalf.first),
      _link.info.seed,
      isFinal: _link.info.isFinal,
    );
    return _run.firstHalf();
  }

  @override
  Future<MatchResult> submitHalfTimePlan(TeamPlan plan) async {
    await _link.sendPlan(MatchHalf.second, plan);
    final plans = await _link.plans(MatchHalf.second);
    final result = _run.secondHalf(plans, hasShootout: false);
    if (result.winner == null) {
      _duel = PenaltyDuel(plans, _link.info.seed);
    } else {
      _link.settle();
    }
    return result;
  }

  @override
  PenaltyDuel? get duel => _duel;

  @override
  Future<PenaltyZone> rivalZone(PenaltyZone mine) async {
    final duel = _duel!;
    final kick = duel.kicks.length;
    unawaited(_link.sendZone(kick, mine));
    final rival = await _link.rivalZone(kick);
    // By then the kick has been taken with it.
    Timer.run(() {
      if (duel.isOver && !_isDisposed) _link.settle();
    });
    return rival;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer.cancel();
    _bidsChanged.cancel();
    _link.close();
    _state.dispose();
    _firstPlanAt.dispose();
    _walkover.dispose();
  }

  void _onBids(List<LoggedBid> bids) {
    _bids = bids;
    // From the start, because bids may arrive out of order.
    _state.value = replayBids(_start, bids, now());
  }

  void _tick() {
    final next = _engine.tick(_state.value, now());
    if (!identical(next, _state.value)) _state.value = next;
  }
}
