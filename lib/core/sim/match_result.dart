import '../models/side.dart';

enum MatchEventType { kickOff, goal, save, miss, card, halfTime, fullTime }

/// One moment of the match. The text is written by the narration, not here.
class MatchEvent {
  const MatchEvent(
    this.minute,
    this.type, {
    this.side,
    this.playerId,
    this.assistId,
  });

  factory MatchEvent.fromJson(Map<String, dynamic> json) => MatchEvent(
    json['minute'] as int,
    MatchEventType.values.byName(json['type'] as String),
    side: json['side'] == null
        ? null
        : Side.values.byName(json['side'] as String),
    playerId: json['playerId'] as String?,
    assistId: json['assistId'] as String?,
  );

  final int minute;
  final MatchEventType type;

  /// The attacking side, or the booked player's side for a card.
  final Side? side;
  final String? playerId;
  final String? assistId;

  Map<String, dynamic> toJson() => {
    'minute': minute,
    'type': type.name,
    'side': side?.name,
    'playerId': playerId,
    'assistId': assistId,
  };
}

class PenaltyKick {
  const PenaltyKick(this.side, this.playerId, {required this.scored});

  factory PenaltyKick.fromJson(Map<String, dynamic> json) => PenaltyKick(
    Side.values.byName(json['side'] as String),
    json['playerId'] as String,
    scored: json['scored'] as bool,
  );

  final Side side;
  final String playerId;
  final bool scored;

  Map<String, dynamic> toJson() => {
    'side': side.name,
    'playerId': playerId,
    'scored': scored,
  };
}

class MatchResult {
  const MatchResult({
    required this.teamScores,
    required this.events,
    this.penalties = const [],
  });

  factory MatchResult.fromJson(Map<String, dynamic> json) => MatchResult(
    teamScores: {
      for (final side in Side.values)
        side: ((json['teamScores'] as Map)[side.name] as num).toDouble(),
    },
    events: [
      for (final event in json['events'] as List)
        MatchEvent.fromJson(Map<String, dynamic>.from(event as Map)),
    ],
    penalties: [
      for (final kick in json['penalties'] as List)
        PenaltyKick.fromJson(Map<String, dynamic>.from(kick as Map)),
    ],
  );

  /// Three goals to nil, for a match the other player walked away from.
  factory MatchResult.walkover(Side winner) => MatchResult(
    teamScores: const {Side.home: 0, Side.away: 0},
    events: [
      for (var i = 0; i < 3; i++)
        MatchEvent(90, MatchEventType.goal, side: winner),
    ],
  );

  final Map<Side, double> teamScores;

  /// In playing order, from kick-off to full time.
  final List<MatchEvent> events;

  /// Empty unless the match was a draw.
  final List<PenaltyKick> penalties;

  /// Goals up to and including [minute].
  int goals(Side side, {int minute = 90}) => events
      .where(
        (e) =>
            e.type == MatchEventType.goal &&
            e.side == side &&
            e.minute <= minute,
      )
      .length;

  int penaltyGoals(Side side) =>
      penalties.where((kick) => kick.side == side && kick.scored).length;

  Side get winner {
    final home = goals(Side.home) * 100 + penaltyGoals(Side.home);
    final away = goals(Side.away) * 100 + penaltyGoals(Side.away);
    return home > away ? Side.home : Side.away;
  }

  Map<String, dynamic> toJson() => {
    'teamScores': {for (final side in Side.values) side.name: teamScores[side]},
    'events': [for (final event in events) event.toJson()],
    'penalties': [for (final kick in penalties) kick.toJson()],
  };
}
