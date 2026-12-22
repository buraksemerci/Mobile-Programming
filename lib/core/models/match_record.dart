import '../sim/match_result.dart';
import 'club.dart';
import 'side.dart';

enum Outcome { win, draw, loss }

/// A finished match, as it is kept in the match history.
class MatchRecord {
  const MatchRecord({
    required this.opponent,
    required this.goals,
    required this.conceded,
    required this.isWon,
    required this.playedAt,
    this.penalties = 0,
    this.penaltiesConceded = 0,
    this.mySide,
    this.result,
  });

  factory MatchRecord.fromJson(Map<String, dynamic> json) => MatchRecord(
    opponent: Club.fromJson(Map<String, dynamic>.from(json['opponent'] as Map)),
    goals: json['goals'] as int,
    conceded: json['conceded'] as int,
    penalties: json['penalties'] as int,
    penaltiesConceded: json['penaltiesConceded'] as int,
    isWon: json['isWon'] as bool,
    playedAt: DateTime.parse(json['playedAt'] as String),
    mySide: switch (json['mySide']) {
      final String name => Side.values.byName(name),
      _ => null,
    },
    result: switch (json['result']) {
      final Map<dynamic, dynamic> result => MatchResult.fromJson(
        Map<String, dynamic>.from(result),
      ),
      _ => null,
    },
  );

  final Club opponent;
  final int goals;
  final int conceded;
  final int penalties;
  final int penaltiesConceded;

  /// After penalties, if there were any.
  final bool isWon;
  final DateTime playedAt;

  /// The side I played on and what happened; null in records from before
  /// these were kept.
  final Side? mySide;
  final MatchResult? result;

  bool get hasDetails => mySide != null && result != null;

  bool get hasPenalties => penalties + penaltiesConceded > 0;

  /// A match that went to penalties has a winner.
  Outcome get outcome => isWon
      ? Outcome.win
      : goals == conceded && !hasPenalties
      ? Outcome.draw
      : Outcome.loss;

  Map<String, dynamic> toJson() => {
    'opponent': opponent.toJson(),
    'goals': goals,
    'conceded': conceded,
    'penalties': penalties,
    'penaltiesConceded': penaltiesConceded,
    'isWon': isWon,
    'playedAt': playedAt.toIso8601String(),
    if (mySide case final side?) 'mySide': side.name,
    if (result case final result?) 'result': result.toJson(),
  };
}
