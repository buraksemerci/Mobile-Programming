import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/widgets/leave_match.dart';
import '../../core/draft/auction_state.dart';
import '../../core/models/club.dart';
import '../../core/models/match_record.dart';
import '../../core/models/pack.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/match_result.dart';
import '../../services/game_store.dart';
import '../../services/match_room.dart';
import '../draft/draft_screen.dart';
import '../draft/table_layout.dart';
import '../pack/guide.dart';
import '../plan/plan_screen.dart';
import '../plan/plan_view_model.dart';
import 'match_screen.dart';
import 'result_screen.dart';
import 'meet_screen.dart';
import 'penalty_screen.dart';

enum _Stage {
  versus,
  draft,
  plan,
  firstHalf,
  halfTime,
  secondHalf,
  penalties,
  result,
}

/// One match from the first handshake to the result. Every stage ends by
/// itself, so two phones stay together.
class MatchFlow extends StatefulWidget {
  const MatchFlow({
    super.key,
    required this.store,
    required this.rival,
    required this.createRoom,
    required this.onAgain,
    this.onResult,
    this.onGift,
    this.onStage,
    this.searchMs = 0,
  });

  /// How long a rival is looked for before the match; 0 when it is known.
  final int searchMs;

  /// Longest wait for the first plan, in case both put the phone away.
  static const planMs = 120000;

  /// Both have the same time for their changes at half time.
  static const halfTimeMs = 30000;

  final GameStore store;
  final Club rival;

  /// Opens the room; the first card is dealt at once.
  final MatchRoom Function() createRoom;

  /// Null when there is no rematch.
  final VoidCallback? onAgain;

  /// Told the result as soon as it is decided.
  final ValueChanged<MatchResult>? onResult;

  /// Told where the won pack lies as the menu takes over.
  final ValueChanged<Rect>? onGift;

  /// Told the name of every stage as it is shown; for the transition lab.
  final ValueChanged<String>? onStage;

  @override
  State<MatchFlow> createState() => _MatchFlowState();
}

class _MatchFlowState extends State<MatchFlow> {
  _Stage _stage = _Stage.versus;
  MatchRoom? _room;
  PlanViewModel? _plan;
  MatchResult? _firstHalf;
  MatchResult? _result;

  /// A level match whose shoot-out has yet to be played.
  MatchResult? _level;
  int _halfTimeEnd = 0;
  final _giftKey = GlobalKey();
  Pack? _gift;

  AuctionState get _draft => _room!.state.value;
  Side get _me => _room!.mySide;

  @override
  void dispose() {
    _plan?.dispose();
    _room?.walkover.removeListener(_onWalkover);
    _room?.dispose();
    super.dispose();
  }

  void _leave() => Navigator.pop(context);

  bool get _canLeave => _room?.canLeave ?? false;

  /// The shoot-out draws its own, light on the dark stand.
  bool get _hasCross =>
      _canLeave &&
      _stage != _Stage.versus &&
      _stage != _Stage.penalties &&
      _stage != _Stage.result;

  void _giveUp() {
    if (mounted && _stage != _Stage.result) _leave();
  }

  Future<void> _ask() async {
    if (await askToLeave(context)) _giveUp();
  }

  void _home() {
    final place = _gift == null ? null : placeOnScreen(_giftKey);
    if (place != null) widget.onGift?.call(place);
    _leave();
  }

  void _startDraft() => setState(() {
    _room = widget.createRoom()..walkover.addListener(_onWalkover);
    _stage = _Stage.draft;
  });

  void _startPlan() => setState(() {
    _plan = PlanViewModel(
      PlanViewModel.inOrder(_draft.squad(_me)),
      boostIds: widget.store.boostIds,
      boostLevels: widget.store.boostLevels,
    )..takePlaces();
    _stage = _Stage.plan;
  });

  Future<void> _play(TeamPlan plan) async {
    final firstHalf = await _room!.submitPlan(plan);
    if (!mounted || _result != null) return;
    setState(() {
      _firstHalf = firstHalf;
      _stage = _Stage.firstHalf;
    });
  }

  void _startHalfTime() {
    _plan!.startHalfTime(_firstHalf!.strength);
    _halfTimeEnd = _room!.now() + MatchFlow.halfTimeMs;
    setState(() => _stage = _Stage.halfTime);
  }

  Future<void> _playOn(TeamPlan plan) async {
    final result = await _room!.submitHalfTimePlan(plan);
    if (!mounted || _result != null) return;
    _room!.duel == null ? _save(result) : _level = result;
    setState(() => _stage = _Stage.secondHalf);
  }

  /// The other player is gone: straight to the result.
  void _onWalkover() {
    final winner = _room!.walkover.value;
    if (winner == null || _result != null) return;
    _save(MatchResult.walkover(winner));
    setState(() => _stage = _Stage.result);
  }

  void _save(MatchResult result) {
    _result = result;
    widget.onResult?.call(result);
    // Saved before it is shown: closing the app does not undo a defeat.
    widget.store.addMatch(
      MatchRecord(
        opponent: widget.rival,
        goals: result.goals(_me),
        conceded: result.goals(_me.other),
        penalties: result.penaltyGoals(_me),
        penaltiesConceded: result.penaltyGoals(_me.other),
        isWon: result.winner == _me,
        playedAt: DateTime.now(),
        mySide: _me,
        result: result,
      ),
    );
    if (result.winner != _me || widget.store.keeper == null) return;
    final pack = Pack.draw(
      Random(),
      isFull: (boost) => widget.store.cardsNeeded(boost) == null,
    );
    if (widget.store.addPack(pack)) _gift = pack;
  }

  /// The plan phase starts when the full squads have been shown. Once one
  /// player is ready, the other has [PlanScreen.hurryMs] left.
  int _planTimeLeft() {
    final end = _draft.deadline + DraftScreen.revealMs + MatchFlow.planMs;
    final firstPlanAt = _room!.firstPlanAt.value;
    return min(
          end,
          firstPlanAt == null ? end : firstPlanAt + PlanScreen.hurryMs,
        ) -
        _room!.now();
  }

  @override
  // The draft table turns into the coach's screen without a cut.
  Widget build(BuildContext context) {
    widget.onStage?.call(_stage.name);
    return AnimatedSwitcher(
      // From the draft to the result every screen hands over to the next by
      // itself.
      duration: _stage != _Stage.result
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: KeyedSubtree(
        key: ValueKey(_stage == _Stage.penalties ? _Stage.secondHalf : _stage),
        child: Stack(
          children: [
            Positioned.fill(child: _screen()),
            if (_hasCross)
              Positioned(
                left: 8,
                top: MediaQuery.paddingOf(context).top,
                child: LeaveCross(onLeave: _giveUp),
              ),
          ],
        ),
      ),
    );
  }

  Widget _screen() => switch (_stage) {
    _Stage.versus => PopScope(
      canPop: false,
      child: MeetScreen(
        mine: widget.store.club!,
        rival: widget.rival,
        searchMs: widget.searchMs,
        onCancel: _leave,
        onDone: _startDraft,
      ),
    ),
    _Stage.draft => DraftScreen(
      room: _room!,
      onFinished: _startPlan,
      onLeave: _canLeave ? _ask : null,
    ),
    _Stage.plan => _planScreen(
      timeLeft: _planTimeLeft,
      onReady: _play,
      enterFrom: _fromFan,
    ),
    _Stage.firstHalf => _matchScreen(
      _firstHalf!,
      isHalfTime: true,
      onOver: _startHalfTime,
    ),
    _Stage.halfTime => _planScreen(
      slideIn: true,
      halfTime: (_firstHalf!.goals(_me), _firstHalf!.goals(_me.other)),
      timeLeft: () => _halfTimeEnd - _room!.now(),
      onReady: _playOn,
    ),
    // The kicks come up over the match that has just ended.
    _Stage.secondHalf || _Stage.penalties => Stack(
      children: [
        Positioned.fill(
          child: _matchScreen(
            _level ?? _result!,
            from: 1,
            onOver: () => setState(
              () => _stage = _level == null ? _Stage.result : _Stage.penalties,
            ),
          ),
        ),
        if (_stage == _Stage.penalties)
          Positioned.fill(
            child: PenaltyScreen(
              clubs: _room!.clubs,
              me: _me,
              duel: _room!.duel!,
              rivalZone: _room!.rivalZone,
              keeper: widget.store.keeper,
              onDecided: (kicks) => _save(_level!.withPenalties(kicks)),
              onOver: () => setState(() => _stage = _Stage.result),
              // A decided match can no longer be given up.
              onLeave: _canLeave && _result == null ? _giveUp : null,
            ),
          ),
      ],
    ),
    _Stage.result => ResultScreen(
      clubs: _room!.clubs,
      me: _me,
      result: _result!,
      players: _players,
      onAgain: widget.onAgain,
      onHome: _home,
      isNew: true,
      keeper: widget.store.keeper,
      gift: _gift,
      giftKey: _giftKey,
    ),
  };

  Widget _planScreen({
    required int Function() timeLeft,
    required ValueChanged<TeamPlan> onReady,
    (int, int)? halfTime,
    Map<String, FanPlace> Function(Size size)? enterFrom,
    bool slideIn = false,
  }) => PlanScreen(
    enterFrom: enterFrom,
    slideIn: slideIn,
    viewModel: _plan!,
    club: _room!.clubs[_me]!,
    keeper: widget.store.keeper,
    rival: widget.rival,
    rivalSquad: _draft.squad(_me.other),
    halfTime: halfTime,
    // The bot waits as long as it takes.
    remainingMs: _room!.canLeave ? null : timeLeft,
    onLeave: _canLeave ? _ask : null,
    onReady: onReady,
  );

  Widget _matchScreen(
    MatchResult result, {
    required VoidCallback onOver,
    int from = 0,
    bool isHalfTime = false,
  }) => MatchScreen(
    keeper: widget.store.keeper,
    hasCross: _canLeave,
    clubs: _room!.clubs,
    me: _me,
    result: result,
    from: from,
    isHalfTime: isHalfTime,
    players: _players,
    onOver: onOver,
    coach: (
      formation: _plan!.formation,
      squad: _plan!.squad,
      tired: from == 0
          ? null
          : [for (var i = 0; i < _plan!.squad.length; i++) _plan!.tired(i)],
    ),
  );

  /// Where my cards lay in the fan when the draft ended.
  Map<String, FanPlace> _fromFan(Size size) {
    final layout = TableLayout(size, _me);
    final squad = _draft.squad(_me);
    return {
      for (final (i, card) in squad.indexed)
        card.id: layout.fan(_me, i, squad.length.toDouble()),
    };
  }

  Map<String, PlayerCard> get _players => {
    for (final card in _draft.pool) card.id: card,
  };
}
