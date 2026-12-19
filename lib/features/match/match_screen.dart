import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/club.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';
import 'match_playback.dart';
import 'narration.dart';
import 'scoreboard.dart';

/// S8 · the match, minute by minute: my moments on the left, the rival's on
/// the right.
class MatchScreen extends StatefulWidget {
  const MatchScreen({
    super.key,
    required this.clubs,
    required this.me,
    required this.result,
    required this.players,
    required this.onOver,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final MatchResult result;

  /// Everyone on the pitch, by id.
  final Map<String, PlayerCard> players;
  final VoidCallback onOver;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late MatchPlayback _playback = MatchPlayback(widget.result, 0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final next = MatchPlayback(widget.result, elapsed.inMilliseconds);
    if (next.goal != null && next.goal != _playback.goal) {
      HapticFeedback.heavyImpact();
    }
    if (next.kicks > _playback.kicks) HapticFeedback.mediumImpact();
    setState(() => _playback = next);
    if (next.isOver) _finish();
  }

  void _finish() {
    if (!_ticker.isActive) return;
    _ticker.stop();
    widget.onOver();
  }

  Color _color(Side side) =>
      side == widget.me ? FbdColors.ink : FbdColors.accent;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: Stack(
        children: [
          TableView(
            builder: (context, size) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  _board(),
                  const SizedBox(height: 12),
                  if (_playback.minute == 90 &&
                      widget.result.penalties.isNotEmpty) ...[
                    _penalties(),
                    const SizedBox(height: 12),
                  ],
                  Expanded(child: _feed()),
                  const SizedBox(height: 12),
                  FbdButton(
                    'Skip',
                    style: FbdButtonStyle.tertiary,
                    onPressed: _finish,
                  ),
                ],
              ),
            ),
          ),
          if (_playback.goal case final goal?)
            Positioned.fill(child: IgnorePointer(child: _goal(goal))),
        ],
      ),
    ),
  );

  Widget _board() => Container(
    color: FbdColors.ink,
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    child: Column(
      children: [
        Scoreboard(
          clubs: widget.clubs,
          me: widget.me,
          result: widget.result,
          minute: _playback.minute,
        ),
        Text(
          "${_playback.minute}'",
          style: FbdText.titleM.copyWith(color: FbdColors.paper),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: _playback.minute / 90,
            child: Container(height: 6, color: FbdColors.accent),
          ),
        ),
      ],
    ),
  );

  Widget _penalties() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: FbdColors.raised,
      border: Border.all(color: FbdColors.ink, width: 2),
    ),
    child: PenaltyDots(
      clubs: widget.clubs,
      me: widget.me,
      kicks: widget.result.penalties.take(_playback.kicks).toList(),
    ),
  );

  Widget _feed() {
    final events = _playback.events.toList().reversed.toList();
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: events.length,
      separatorBuilder: (context, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _event(events[index]),
    );
  }

  Widget _event(MatchEvent event) {
    final side = event.side;
    final isGoal = event.type == MatchEventType.goal;
    final color = side == null ? FbdColors.ink : _color(side);
    final player = widget.players[event.playerId];
    final text = [
      "${event.minute}'",
      narrate(event),
      if (player != null) nameUpperCase(player.name.split(' ').last),
    ].join('  ');
    return Align(
      alignment: side == null
          ? Alignment.center
          : side == widget.me
          ? Alignment.centerLeft
          : Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isGoal ? color : FbdColors.raised,
          border: Border.all(color: color, width: 2),
        ),
        child: Text(
          text,
          style: FbdText.titleM.copyWith(
            fontSize: isGoal ? 20 : 15,
            color: isGoal ? FbdColors.paper : color,
          ),
        ),
      ),
    );
  }

  /// The whole screen takes the colour of the side that scored.
  Widget _goal(MatchEvent goal) {
    final progress = _playback.goalProgress;
    final isStill = MediaQuery.disableAnimationsOf(context);
    final landed = isStill
        ? 1.0
        : Curves.easeOutBack.transform(min(progress * 5, 1));
    final fade = min((1 - progress) * 5, 1.0);
    return Opacity(
      opacity: fade,
      child: ColoredBox(
        color: _color(goal.side!).withValues(alpha: 0.92),
        child: Center(
          child: Transform.scale(
            scale: 2.4 - 1.4 * landed,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'GOAL',
                  style: FbdText.timer.copyWith(color: FbdColors.paper),
                ),
                Text(
                  nameUpperCase(widget.players[goal.playerId]!.name),
                  style: FbdText.titleL.copyWith(color: FbdColors.paper),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
