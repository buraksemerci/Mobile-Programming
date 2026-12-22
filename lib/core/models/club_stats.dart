import 'match_record.dart';

/// The past of a club in numbers.
class ClubStats {
  const ClubStats({
    required this.goalsPerMatch,
    required this.cleanSheets,
    required this.longestRun,
    required this.biggestWin,
    required this.form,
  });

  /// [matches] are newest first, as in the match history.
  factory ClubStats.of(List<MatchRecord> matches) {
    var goals = 0, cleanSheets = 0, run = 0, longestRun = 0;
    (int, int)? biggest;
    for (final match in matches) {
      goals += match.goals;
      if (match.conceded == 0) cleanSheets++;
      run = match.outcome == Outcome.win ? run + 1 : 0;
      if (run > longestRun) longestRun = run;
      // A win on penalties was level in play.
      if (match.outcome == Outcome.win && match.goals > match.conceded) {
        final score = (match.goals, match.conceded);
        if (biggest == null || _isBigger(score, biggest)) biggest = score;
      }
    }
    return ClubStats(
      goalsPerMatch: matches.isEmpty ? 0 : goals / matches.length,
      cleanSheets: cleanSheets,
      longestRun: longestRun,
      biggestWin: biggest,
      form: [for (final match in matches.take(5)) match.outcome].reversed
          .toList(),
    );
  }

  /// By a wider margin or, if that is the same, with more goals.
  static bool _isBigger((int, int) a, (int, int) b) {
    final margin = (a.$1 - a.$2) - (b.$1 - b.$2);
    return margin > 0 || margin == 0 && a.$1 > b.$1;
  }

  final double goalsPerMatch;
  final int cleanSheets;

  /// Most wins in a row; wins on penalties count.
  final int longestRun;

  /// Goals scored and conceded; null without a win in play.
  final (int, int)? biggestWin;

  /// The last five outcomes, the newest at the end.
  final List<Outcome> form;
}
