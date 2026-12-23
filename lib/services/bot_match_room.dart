import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/bot/bot_player.dart';
import '../core/draft/auction_engine.dart';
import '../core/draft/auction_state.dart';
import '../core/draft/player_pool.dart';
import '../core/models/club.dart';
import '../core/models/player_card.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/sim/match_result.dart';
import '../core/sim/match_run.dart';
import '../core/sim/penalty_duel.dart';
import 'match_room.dart';

/// A match against [BotPlayer] that runs entirely on this phone.
class BotMatchRoom implements MatchRoom {
  BotMatchRoom({
    required List<PlayerCard> players,
    required this.clubs,
    Random? random,
    int Function()? clock,
  }) : _random = random ?? Random(),
       _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _bot = BotPlayer(mySide.other, random: _random);
    _state = ValueNotifier(
      _engine.start(
        generatePool(players, _random.nextInt(0x100000000)),
        Side.values[_random.nextInt(2)],
        now(),
      ),
    );
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    _planBotMove();
  }

  static const _engine = AuctionEngine();

  final Random _random;
  final int Function() _clock;
  late final BotPlayer _bot;
  late final ValueNotifier<AuctionState> _state;
  late final Timer _timer;

  late final int _seed = _random.nextInt(0x100000000);
  late final MatchRun _run;
  late final MatchResult _firstHalf;
  PenaltyDuel? _duel;
  late final _penaltyBot = PenaltyBot(_random);

  /// When the bot acts on the current state, as if it were thinking.
  int? _botMovesAt;

  @override
  final Map<Side, Club> clubs;

  @override
  Side get mySide => Side.home;

  @override
  bool get canLeave => true;

  @override
  ValueListenable<int?> get firstPlanAt => neverPlanned;

  @override
  ValueListenable<Side?> get walkover => neverWalkover;

  @override
  ValueListenable<AuctionState> get state => _state;

  @override
  int now() => _clock();

  @override
  Future<void> placeBid(int amount) async => _bid(mySide, amount);

  @override
  Future<MatchResult> submitPlan(TeamPlan plan) async {
    _run = MatchRun({
      mySide: plan,
      _bot.side: _bot.makePlan(_state.value),
    }, _seed);
    return _firstHalf = _run.firstHalf();
  }

  @override
  Future<MatchResult> submitHalfTimePlan(TeamPlan plan) async {
    final botPlan = _bot.makeHalfTimePlan(
      _state.value,
      _run.before[_bot.side]!,
      _firstHalf,
    );
    final plans = {mySide: plan, _bot.side: botPlan};
    final result = _run.secondHalf(plans);
    if (result.winner == null) _duel = PenaltyDuel(plans, _seed);
    return result;
  }

  @override
  PenaltyDuel? get duel => _duel;

  @override
  Future<PenaltyZone> rivalZone(PenaltyZone mine) async =>
      _penaltyBot.answer(mine, isMyShot: _duel!.side == mySide);

  @override
  void dispose() {
    _timer.cancel();
    _state.dispose();
  }

  void _tick() {
    _set(_engine.tick(_state.value, now()));
    final movesAt = _botMovesAt;
    if (movesAt == null || now() < movesAt) return;
    _botMovesAt = null;
    final amount = _bot.decideBid(_state.value);
    if (amount != null) _bid(_bot.side, amount);
  }

  void _bid(Side side, int amount) {
    if (_engine.check(_state.value, side, amount, now()) != null) return;
    _set(_engine.bid(_state.value, side, amount, now()));
  }

  void _set(AuctionState next) {
    if (identical(next, _state.value)) return;
    _state.value = next;
    _planBotMove();
  }

  void _planBotMove() {
    final state = _state.value;
    final mayBid =
        state.phase == AuctionPhase.bidding && state.leader != _bot.side ||
        state.phase == AuctionPhase.opening && state.opener == _bot.side;
    _botMovesAt = mayBid ? now() + 800 + _random.nextInt(1700) : null;
  }
}
