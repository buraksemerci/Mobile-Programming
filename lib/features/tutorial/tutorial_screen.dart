import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/pack.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/match_result.dart';
import '../draft/draft_screen.dart';
import '../draft/table_layout.dart';
import '../draft/widgets.dart';
import '../match/match_screen.dart';
import '../match/result_screen.dart';
import '../plan/plan_layout.dart';
import '../plan/plan_screen.dart';
import '../plan/plan_view_model.dart';
import 'coach.dart';
import 'tutorial_room.dart';

/// Learning by playing: three cards against a scripted rival, then the
/// line-up. The game stops at every new thing. As the first match of the story
/// it goes on like any other match, only faster, to its result.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({
    super.key,
    required this.players,
    required this.club,
    required this.onDone,
    this.isFirstMatch = false,
    this.keeper,
    this.gift,
    this.onResult,
    this.giftKey,
  });

  final List<PlayerCard> players;

  /// My club, or a stand-in before it is founded.
  final Club? club;

  /// Comes from the story, which has laid the crests and the deck already, and
  /// ends with the result of the match instead of the line-up.
  final bool isFirstMatch;

  /// My own keeper.
  final KeeperLook? keeper;

  /// Told how the first match ended, before it is shown.
  final ValueChanged<MatchResult>? onResult;

  /// What the first match gives; see [ResultScreen.gift].
  final Pack? gift;
  final GlobalKey? giftKey;
  final VoidCallback onDone;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

enum _PlanLesson { swap, bench, tactic, ready }

enum _Stage { draft, plan, match, result }

class _TutorialScreenState extends State<TutorialScreen> {
  /// The slots of the two players who start in each other's place.
  static const _wrongSlots = (0, 5);

  late final _room = TutorialRoom(
    players: widget.players,
    clubs: {
      Side.home:
          widget.club ??
          Club(name: 'You', code: 'YOU', crest: starterCrests.first),
      Side.away: botClubs.first,
    },
  );

  /// A match without its half time goes by three times as fast.
  static const _matchSpeed = 3.0;

  _Stage _stage = _Stage.draft;
  PlanViewModel? _plan;
  MatchResult? _result;
  var _planLesson = _PlanLesson.swap;

  @override
  void dispose() {
    _plan?.dispose();
    _room.dispose();
    super.dispose();
  }

  void _startPlan() {
    final lineup = PlanViewModel.inOrder(_room.state.value.squad(Side.home));
    // From the back: CB CB CM LW RW ST. The left winger and the midfielder
    // change places to fit 2-3-1; then the striker is put in defence.
    final winger = lineup[3];
    lineup[3] = lineup[2];
    lineup[2] = winger;
    final plan = PlanViewModel(lineup)..swap(_wrongSlots.$1, _wrongSlots.$2);
    plan.addListener(() {
      if (_planLesson == _PlanLesson.swap && plan.isEveryoneInPlace) {
        setState(() => _planLesson = _PlanLesson.bench);
      }
    });
    setState(() {
      _plan = plan;
      _stage = _Stage.plan;
    });
  }

  Future<void> _play(TeamPlan plan) async {
    if (!widget.isFirstMatch) return widget.onDone();
    final result = await _room.submitPlan(plan);
    if (!mounted) return;
    widget.onResult?.call(result);
    setState(() {
      _result = result;
      _stage = _Stage.match;
    });
  }

  /// Where my cards lay in the fan when the draft ended.
  Map<String, FanPlace> _fromFan(Size size) {
    final layout = TableLayout(size, Side.home);
    final squad = _room.state.value.squad(Side.home);
    return {
      for (final (i, card) in squad.indexed)
        card.id: layout.fan(Side.home, i, squad.length.toDouble()),
    };
  }

  Map<String, PlayerCard> get _players => {
    for (final card in _room.state.value.pool) card.id: card,
  };

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    // In a match every screen up to the result hands over to the next by
    // itself.
    duration: widget.isFirstMatch && _stage != _Stage.result
        ? Duration.zero
        : const Duration(milliseconds: 300),
    child: KeyedSubtree(key: ValueKey(_stage), child: _screen()),
  );

  Widget _screen() {
    final plan = _plan;
    return switch (_stage) {
      _Stage.draft => DraftScreen(
        room: _room,
        onFinished: _startPlan,
        hasDeck: widget.isFirstMatch,
        coach: (layout) => ValueListenableBuilder(
          valueListenable: _room.lesson,
          builder: (context, lesson, _) => lesson == null
              ? const SizedBox.shrink()
              : Coach(
                  text: _words(context.text, lesson.text),
                  holes: [_target(layout, lesson.target)],
                  onTap: lesson.bid == null ? _room.next : null,
                  onSkip: widget.onDone,
                ),
        ),
      ),
      _Stage.plan => PlanScreen(
        keeper: widget.keeper,
        enterFrom: widget.isFirstMatch ? _fromFan : null,
        viewModel: plan!,
        club: _room.clubs[Side.home]!,
        rival: _room.clubs[Side.away]!,
        rivalSquad: _room.state.value.squad(Side.away),
        onReady: _play,
        coach: (layout) => _planCoach(layout, plan),
      ),
      _Stage.match => MatchScreen(
        clubs: _room.clubs,
        me: Side.home,
        result: _result!,
        players: _players,
        speed: _matchSpeed,
        onOver: () => setState(() => _stage = _Stage.result),
        coach: (formation: plan!.formation, squad: plan.squad, tired: null),
      ),
      _Stage.result => ResultScreen(
        clubs: _room.clubs,
        me: Side.home,
        result: _result!,
        players: _players,
        onAgain: null,
        onHome: widget.onDone,
        keeper: widget.keeper,
        gift: widget.gift,
        giftKey: widget.giftKey,
      ),
    };
  }

  static String _words(AppText text, LessonText lesson) => switch (lesson) {
    LessonText.card => text.lessonCard,
    LessonText.bid => text.lessonBid,
    LessonText.timer => text.lessonTimer,
    LessonText.coins => text.lessonCoins,
    LessonText.rival => text.lessonRival,
    LessonText.jump => text.lessonJump,
    LessonText.wait => text.lessonWait,
    LessonText.free => text.lessonFree,
  };

  Rect _target(TableLayout layout, LessonTarget target) {
    final bar = layout.bidBar;
    final button = (bar.width - 16) / 3;
    return switch (target) {
      // With its frame, the deck behind it and room to lean.
      LessonTarget.card => Rect.fromLTRB(
        layout.card.left - TimerFrame.thickness,
        layout.card.top - TimerFrame.thickness - TableLayout.lean,
        layout.card.right + TableLayout.deckOffset.dx * TableLayout.deckDepth,
        layout.card.bottom + TableLayout.deckOffset.dy * TableLayout.deckDepth,
      ),
      LessonTarget.timer => layout.status,
      LessonTarget.myTeam => Rect.fromLTRB(
        bar.left,
        layout.status.bottom,
        bar.right,
        bar.top - 4,
      ),
      LessonTarget.raiseOne => bar.topLeft & Size(button, bar.height),
      LessonTarget.raiseFive =>
        bar.topLeft.translate(button + 8, 0) & Size(button, bar.height),
    };
  }

  Widget _planCoach(PlanLayout layout, PlanViewModel plan) =>
      switch (_planLesson) {
        _PlanLesson.swap => Coach(
          text: context.text.lessonSwap,
          holes: [
            layout.slot(plan.formation, _wrongSlots.$1),
            layout.slot(plan.formation, _wrongSlots.$2),
          ],
          onSkip: widget.onDone,
        ),
        _PlanLesson.bench => Coach(
          text: context.text.lessonBench,
          holes: [layout.bench],
          onTap: () => setState(() => _planLesson = _PlanLesson.tactic),
          onSkip: widget.onDone,
        ),
        _PlanLesson.tactic => Coach(
          text: context.text.lessonTactic,
          holes: [layout.tactics],
          onTap: () => setState(() => _planLesson = _PlanLesson.ready),
          onSkip: widget.onDone,
        ),
        _PlanLesson.ready => Coach(
          text: context.text.lessonReady,
          holes: [layout.ready],
          onSkip: widget.onDone,
        ),
      };
}
