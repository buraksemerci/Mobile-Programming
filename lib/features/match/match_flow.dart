import 'package:flutter/material.dart';

import '../../core/draft/auction_state.dart';
import '../../core/models/club.dart';
import '../../core/models/match_record.dart';
import '../../core/models/side.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/match_result.dart';
import '../../services/game_store.dart';
import '../../services/match_room.dart';
import '../draft/draft_screen.dart';
import '../plan/plan_screen.dart';
import '../plan/plan_view_model.dart';
import 'match_screen.dart';
import 'result_screen.dart';
import 'versus.dart';

enum _Stage { versus, draft, plan, match, result }

/// One match from the first handshake to the result. Every stage ends by
/// itself, so two phones stay together.
class MatchFlow extends StatefulWidget {
  const MatchFlow({
    super.key,
    required this.store,
    required this.rival,
    required this.createRoom,
    required this.onAgain,
  });

  static const planMs = 45000;

  final GameStore store;
  final Club rival;

  /// Opens the room; the first card is dealt at once.
  final MatchRoom Function() createRoom;
  final VoidCallback onAgain;

  @override
  State<MatchFlow> createState() => _MatchFlowState();
}

class _MatchFlowState extends State<MatchFlow> {
  _Stage _stage = _Stage.versus;
  MatchRoom? _room;
  PlanViewModel? _plan;
  MatchResult? _result;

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

  void _startDraft() => setState(() {
    _room = widget.createRoom()..walkover.addListener(_onWalkover);
    _stage = _Stage.draft;
  });

  void _startPlan() => setState(() {
    _plan = PlanViewModel(
      PlanViewModel.fromBack(_draft.squad(_me)),
      boostIds: widget.store.boostIds,
    );
    _stage = _Stage.plan;
  });

  Future<void> _play(TeamPlan plan) async {
    final result = await _room!.submitPlan(plan);
    if (!mounted || _result != null) return;
    _save(result);
    setState(() => _stage = _Stage.match);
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
      ),
    );
  }

  /// The plan phase starts when the full squads have been shown.
  int _planTimeLeft() =>
      _draft.deadline + DraftScreen.revealMs + MatchFlow.planMs - _room!.now();

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 300),
    child: KeyedSubtree(key: ValueKey(_stage), child: _screen()),
  );

  Widget _screen() => switch (_stage) {
    _Stage.versus => PopScope(
      canPop: false,
      child: VersusScreen(
        mine: widget.store.club!,
        rival: widget.rival,
        onDone: _startDraft,
      ),
    ),
    _Stage.draft => DraftScreen(room: _room!, onFinished: _startPlan),
    _Stage.plan => PlanScreen(
      viewModel: _plan!,
      club: _room!.clubs[_me]!,
      rival: widget.rival,
      rivalSquad: _draft.squad(_me.other),
      remainingMs: _planTimeLeft,
      onLeave: _room!.canLeave ? _leave : null,
      onReady: _play,
    ),
    _Stage.match => MatchScreen(
      clubs: _room!.clubs,
      me: _me,
      result: _result!,
      players: {for (final card in _draft.pool) card.id: card},
      onOver: () => setState(() => _stage = _Stage.result),
    ),
    _Stage.result => ResultScreen(
      clubs: _room!.clubs,
      me: _me,
      result: _result!,
      onAgain: widget.onAgain,
      onHome: _leave,
    ),
  };
}
