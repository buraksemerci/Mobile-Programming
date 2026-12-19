import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/features/match/match_playback.dart';

void main() {
  const goal = MatchEvent(10, MatchEventType.goal, side: Side.home);
  const result = MatchResult(
    teamScores: {Side.home: 80, Side.away: 80},
    events: [goal],
    penalties: [
      PenaltyKick(Side.home, 'p001', scored: true),
      PenaltyKick(Side.away, 'p002', scored: false),
    ],
  );
  const kickOff = 10 * MatchPlayback.minuteMs;
  const fullTime = 90 * MatchPlayback.minuteMs + MatchPlayback.goalMs;

  test('the clock stands still during a goal', () {
    expect(MatchPlayback(result, kickOff - 1).goal, isNull);
    final start = MatchPlayback(result, kickOff);
    final end = MatchPlayback(result, kickOff + MatchPlayback.goalMs - 1);
    expect((start.minute, start.goal), (10, goal));
    expect((end.minute, end.goal), (10, goal));
    expect(MatchPlayback(result, kickOff + MatchPlayback.goalMs).goal, isNull);
  });

  test('penalties follow the full time whistle one by one', () {
    final whistle = MatchPlayback(result, fullTime);
    expect((whistle.minute, whistle.kicks, whistle.isOver), (90, 0, false));
    final first = MatchPlayback(result, fullTime + MatchPlayback.kickMs);
    expect(first.kicks, 1);
    final end = MatchPlayback(
      result,
      fullTime + 2 * MatchPlayback.kickMs + MatchPlayback.endMs,
    );
    expect((end.kicks, end.isOver), (2, true));
  });
}
