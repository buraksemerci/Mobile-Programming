import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/bot/bot_player.dart';
import '../../core/draft/auction_engine.dart';
import '../../core/draft/auction_state.dart';
import '../../core/models/club.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/match_result.dart';
import '../../core/sim/match_run.dart';
import '../../services/match_room.dart';

/// What a lesson points at on the draft table.
enum LessonTarget { card, timer, myTeam, raiseOne, raiseFive }

/// What a lesson says; the words are in the language files.
enum LessonText { card, bid, timer, coins, rival, jump, wait, free }

/// A moment at which the draft stops to explain itself.
class Lesson {
  const Lesson(
    this.text,
    this.target, {
    required this.card,
    required this.phase,
    required this.afterMs,
    this.leader,
    this.bid,
    this.speed = 1,
  });

  final LessonText text;
  final LessonTarget target;

  /// Stops when [card] has been in [phase] for [afterMs], led by [leader].
  final int card;
  final AuctionPhase phase;
  final int afterMs;
  final Side? leader;

  /// The bid that moves on; null when a tap does.
  final int? bid;

  /// How fast the clock runs afterwards, until the card is sold.
  final int speed;
}

/// A draft of three cards that follows a script. Its clock stands still during
/// a [lesson], and everything on the table with it.
class TutorialRoom with NoDuel implements MatchRoom {
  TutorialRoom({required List<PlayerCard> players, required this.clubs})
    : _state = ValueNotifier(
        _engine.start(
          [
            for (final id in _pool)
              players.firstWhere((player) => player.id == id),
          ],
          Side.home,
          0,
        ),
      ) {
    _timer = Timer.periodic(
      const Duration(milliseconds: _stepMs),
      (_) => _tick(),
    );
  }

  static const _engine = AuctionEngine();
  static const _stepMs = 16;

  /// Cards that are bid for. The rest is dealt out, until both squads are
  /// full.
  static const _lessonCards = 3;

  /// The three cards of the lessons, then one for the rival and one for me in
  /// turn until my squad is full; the last ones go to the rival.
  static const _pool = [
    'p001', 'p002', 'p043', //
    'p116', 'p019', 'p076', 'p133', 'p021', 'p135', 'p025', 'p052', //
    'p131', 'p155', 'p129', 'p097', 'p046',
  ];

  static const _tries = 12;

  /// When the rival opens the second card, and with how much.
  static const _rivalBidsAt = 1300;
  static const _rivalBid = 2;

  static const lessons = [
    Lesson(
      LessonText.card,
      LessonTarget.card,
      card: 0,
      phase: AuctionPhase.opening,
      afterMs: 800,
    ),
    Lesson(
      LessonText.bid,
      LessonTarget.raiseOne,
      card: 0,
      phase: AuctionPhase.opening,
      afterMs: 800,
      bid: 1,
    ),
    Lesson(
      LessonText.timer,
      LessonTarget.timer,
      card: 0,
      phase: AuctionPhase.bidding,
      afterMs: 900,
      speed: 3,
    ),
    Lesson(
      LessonText.coins,
      LessonTarget.myTeam,
      card: 0,
      phase: AuctionPhase.sold,
      afterMs: 1400,
    ),
    Lesson(
      LessonText.rival,
      LessonTarget.card,
      card: 1,
      phase: AuctionPhase.bidding,
      afterMs: 800,
      leader: Side.away,
    ),
    Lesson(
      LessonText.jump,
      LessonTarget.raiseFive,
      card: 1,
      phase: AuctionPhase.bidding,
      afterMs: 800,
      leader: Side.away,
      bid: _rivalBid + 5,
      speed: 3,
    ),
    Lesson(
      LessonText.wait,
      LessonTarget.card,
      card: 2,
      phase: AuctionPhase.opening,
      afterMs: 900,
      speed: 4,
    ),
    Lesson(
      LessonText.free,
      LessonTarget.card,
      card: 2,
      phase: AuctionPhase.sold,
      afterMs: 500,
    ),
  ];

  final ValueNotifier<AuctionState> _state;
  final _lesson = ValueNotifier<Lesson?>(null);
  late final Timer _timer;
  int _time = 0;
  int _speed = 1;
  int _nextLesson = 0;

  @override
  final Map<Side, Club> clubs;

  /// The lesson that has stopped the clock, if any.
  ValueListenable<Lesson?> get lesson => _lesson;

  @override
  Side get mySide => Side.home;

  @override
  bool get canLeave => false;

  @override
  ValueListenable<int?> get firstPlanAt => neverPlanned;

  @override
  ValueListenable<Side?> get walkover => neverWalkover;

  @override
  ValueListenable<AuctionState> get state => _state;

  @override
  int now() => _time;

  /// Moves on from a lesson that only asks for a tap.
  void next() {
    if (_lesson.value case Lesson(bid: null)) _resume();
  }

  @override
  Future<void> placeBid(int amount) async {
    if (_lesson.value?.bid != amount) return;
    _resume();
    _state.value = _engine.bid(_state.value, mySide, amount, _time);
  }

  @override
  /// The whole match at once, without changes at half time. A first match is
  /// won: it is the first one of a few in which I score more.
  Future<MatchResult> submitPlan(TeamPlan plan) async {
    final rival = BotPlayer(mySide.other).makePlan(_state.value);
    final plans = {mySide: plan, mySide.other: rival};
    late MatchResult result;
    for (var seed = 1; seed <= _tries; seed++) {
      final run = MatchRun(plans, seed)..firstHalf();
      result = run.secondHalf(plans);
      if (result.winner == mySide) break;
    }
    return result;
  }

  @override
  Future<MatchResult> submitHalfTimePlan(TeamPlan plan) => submitPlan(plan);

  @override
  void dispose() {
    _timer.cancel();
    _state.dispose();
    _lesson.dispose();
  }

  void _resume() {
    _speed = _lesson.value!.speed;
    _nextLesson++;
    _lesson.value = null;
    _stopForLesson();
  }

  void _tick() {
    if (_lesson.value != null) return;
    _time += _stepMs * _speed;

    final before = _state.value;
    var now = _engine.tick(before, _time);
    if (now.phase == AuctionPhase.sold && before.phase != AuctionPhase.sold) {
      _speed = 1;
      if (now.cardIndex == _lessonCards - 1) now = _dealRest(now);
    }
    if (now.cardIndex == 1 &&
        now.phase == AuctionPhase.opening &&
        _elapsed(now) >= _rivalBidsAt) {
      now = _engine.bid(now, mySide.other, _rivalBid, _time);
    }
    if (!identical(now, before)) _state.value = now;
    // The clock runs on after the last card: the table clears by it.
    if (now.phase == AuctionPhase.finished) return;
    _stopForLesson();
  }

  void _stopForLesson() {
    if (_nextLesson >= lessons.length) return;
    final lesson = lessons[_nextLesson];
    final state = _state.value;
    if (state.cardIndex == lesson.card &&
        state.phase == lesson.phase &&
        (lesson.leader == null || state.leader == lesson.leader) &&
        _elapsed(state) >= lesson.afterMs) {
      _lesson.value = lesson;
    }
  }

  int _elapsed(AuctionState state) {
    final length = switch (state.phase) {
      AuctionPhase.opening => AuctionEngine.openingMs,
      AuctionPhase.bidding => AuctionEngine.biddingMs,
      _ => AuctionEngine.soldPauseMs(state),
    };
    return length - (state.deadline - _time);
  }

  AuctionState _dealRest(AuctionState state) {
    final picks = [...state.picks];
    var side = mySide.other;
    for (final card in state.pool.skip(_lessonCards)) {
      final isFull =
          picks.where((pick) => pick.side == side).length == state.squadSize;
      if (isFull) side = side.other;
      picks.add(DraftPick(card: card, side: side, price: 0, auto: true));
      side = side.other;
    }
    final dealt = state.copyWith(picks: picks);
    return dealt.copyWith(
      deadline:
          state.deadline +
          AuctionEngine.soldPauseMs(dealt) -
          AuctionEngine.soldPauseMs(state),
    );
  }
}
