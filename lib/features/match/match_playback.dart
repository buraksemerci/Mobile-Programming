import '../../core/sim/match_result.dart';

/// Where the replay of a finished match stands at one moment. Like the draft,
/// it is worked out from the elapsed time alone.
class MatchPlayback {
  MatchPlayback(this.result, int elapsedMs) {
    var left = elapsedMs;
    for (var next = 1; next <= 90; next++) {
      if (left < minuteMs) {
        minute = next - 1;
        return;
      }
      left -= minuteMs;
      minute = next;
      final goals = result.events.where(
        (event) => event.type == MatchEventType.goal && event.minute == next,
      );
      for (final event in goals) {
        if (left < goalMs) {
          goal = event;
          goalProgress = left / goalMs;
          return;
        }
        left -= goalMs;
      }
    }
    kicks = (left ~/ kickMs).clamp(0, result.penalties.length);
    isOver = left >= result.penalties.length * kickMs + endMs;
  }

  static const minuteMs = 230;

  /// The match stands still while a goal is celebrated.
  static const goalMs = 1700;
  static const kickMs = 800;
  static const endMs = 1500;

  final MatchResult result;

  int minute = 0;
  MatchEvent? goal;
  double goalProgress = 0;

  /// Penalties taken so far.
  int kicks = 0;
  bool isOver = false;

  Iterable<MatchEvent> get events =>
      result.events.where((event) => event.minute <= minute);
}
