import 'club.dart';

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
  });

  factory MatchRecord.fromJson(Map<String, dynamic> json) => MatchRecord(
    opponent: Club.fromJson(Map<String, dynamic>.from(json['opponent'] as Map)),
    goals: json['goals'] as int,
    conceded: json['conceded'] as int,
    penalties: json['penalties'] as int,
    penaltiesConceded: json['penaltiesConceded'] as int,
    isWon: json['isWon'] as bool,
    playedAt: DateTime.parse(json['playedAt'] as String),
  );

  final Club opponent;
  final int goals;
  final int conceded;
  final int penalties;
  final int penaltiesConceded;

  /// After penalties, if there were any.
  final bool isWon;
  final DateTime playedAt;

  /// The result after 90 minutes; penalties do not count.
  Outcome get outcome => goals > conceded
      ? Outcome.win
      : goals < conceded
      ? Outcome.loss
      : Outcome.draw;

  Map<String, dynamic> toJson() => {
    'opponent': opponent.toJson(),
    'goals': goals,
    'conceded': conceded,
    'penalties': penalties,
    'penaltiesConceded': penaltiesConceded,
    'isWon': isWon,
    'playedAt': playedAt.toIso8601String(),
  };
}
