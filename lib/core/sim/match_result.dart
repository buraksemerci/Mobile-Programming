import '../models/side.dart';
import 'engine/match_engine.dart';
import 'penalty_duel.dart';

enum MatchEventType {
  kickOff,
  goal,
  save,
  miss,
  shot,
  block,
  interception,
  corner,
  foul,
  post,
  clearance,
  halfTime,

  /// A substitute comes on for the player in [MatchEvent.assistId].
  substitution,

  /// A final that is level after 90 minutes goes on for another 30.
  extraTime,
  fullTime,
}

/// One moment of the match. The text is written by the narration, not here.
class MatchEvent {
  const MatchEvent(
    this.minute,
    this.type, {
    this.side,
    this.playerId,
    this.assistId,
    this.extra = 0,
    this.isOwnGoal = false,
  });

  factory MatchEvent.fromJson(Map<String, dynamic> json) => MatchEvent(
    json['minute'] as int,
    MatchEventType.values.byName(json['type'] as String),
    side: json['side'] == null
        ? null
        : Side.values.byName(json['side'] as String),
    playerId: json['playerId'] as String?,
    assistId: json['assistId'] as String?,
    extra: json['extra'] as int? ?? 0,
    isOwnGoal: json['ownGoal'] as bool? ?? false,
  );

  final int minute;

  /// Minutes of stoppage time: 45+2 is minute 45, extra 2.
  final int extra;
  final MatchEventType type;

  /// The side the event counts for: the scorer's for a goal, even an own goal.
  final Side? side;
  final String? playerId;
  final String? assistId;
  final bool isOwnGoal;

  Map<String, dynamic> toJson() => {
    'minute': minute,
    'extra': extra,
    'type': type.name,
    'side': side?.name,
    'playerId': playerId,
    'assistId': assistId,
    'ownGoal': isOwnGoal,
  };
}

class PenaltyKick {
  const PenaltyKick(
    this.side,
    this.playerId, {
    required this.scored,
    this.shot,
    this.dive,
    this.isWide = false,
  });

  factory PenaltyKick.fromJson(Map<String, dynamic> json) => PenaltyKick(
    Side.values.byName(json['side'] as String),
    json['playerId'] as String,
    scored: json['scored'] as bool,
  );

  final Side side;
  final String playerId;
  final bool scored;

  /// What both players picked; null when the engine took the kick.
  final PenaltyZone? shot, dive;

  /// Neither in nor saved.
  final bool isWide;

  Map<String, dynamic> toJson() => {
    'side': side.name,
    'playerId': playerId,
    'scored': scored,
  };
}

/// The best player of a match and what he did.
class StarPlayer {
  const StarPlayer({
    required this.id,
    required this.side,
    required this.rating,
    required this.goals,
    required this.assists,
    required this.tackles,
    required this.saves,
  });

  factory StarPlayer.fromJson(Map<String, dynamic> json) => StarPlayer(
    id: json['id'] as String,
    side: Side.values.byName(json['side'] as String),
    rating: (json['rating'] as num).toDouble(),
    goals: json['goals'] as int,
    assists: json['assists'] as int,
    tackles: json['tackles'] as int,
    saves: json['saves'] as int,
  );

  /// A card id, or the keeper of [side].
  final String id;
  final Side side;
  final double rating;
  final int goals, assists, tackles, saves;

  Map<String, dynamic> toJson() => {
    'id': id,
    'side': side.name,
    'rating': rating,
    'goals': goals,
    'assists': assists,
    'tackles': tackles,
    'saves': saves,
  };
}

class MatchResult {
  const MatchResult({
    required this.events,
    this.penalties = const [],
    this.periods = const [],
    this.stats = const {},
    this.star,
    this.strength = const {},
  });

  /// Three goals to nil, for a match the other player walked away from.
  factory MatchResult.walkover(Side winner) => MatchResult(
    events: [
      for (var i = 0; i < 3; i++)
        MatchEvent(90, MatchEventType.goal, side: winner),
    ],
  );

  /// What [toJson] kept; there is no recording to replay.
  factory MatchResult.fromJson(Map<String, dynamic> json) => MatchResult(
    events: [
      for (final goal in json['goals'] as List)
        MatchEvent.fromJson(Map<String, dynamic>.from(goal as Map)),
    ],
    penalties: [
      for (final kick in json['penalties'] as List)
        PenaltyKick.fromJson(Map<String, dynamic>.from(kick as Map)),
    ],
    stats: {
      for (final MapEntry(:key, :value) in (json['stats'] as Map).entries)
        key as String: List<int>.from(value as List),
    },
    star: switch (json['star']) {
      final Map<dynamic, dynamic> star => StarPlayer.fromJson(
        Map<String, dynamic>.from(star),
      ),
      _ => null,
    },
  );

  /// The same match, decided by [penalties].
  MatchResult withPenalties(List<PenaltyKick> penalties) => MatchResult(
    events: events,
    penalties: penalties,
    periods: periods,
    stats: stats,
    star: star,
    strength: strength,
  );

  /// In playing order, from kick-off to full time, or to half time while the
  /// second half has not been played.
  final List<MatchEvent> events;

  /// Empty unless a level match had to have a winner.
  final List<PenaltyKick> penalties;

  /// What the replay shows, one recording for each period that was played.
  final List<Recording> periods;

  /// Shots, passes, tackles and the rest, for home and away.
  final Map<String, List<int>> stats;

  /// Possession of the home side, 0 to 100.
  int get homePossession => stats['possession']?.first ?? 50;

  final StarPlayer? star;

  /// What is left of each card's strength, 0 to 1.
  final Map<String, double> strength;

  bool get isHalfTime =>
      events.isNotEmpty && events.last.type == MatchEventType.halfTime;

  /// Goals up to and including [minute].
  int goals(Side side, {int minute = 200}) => events
      .where(
        (e) =>
            e.type == MatchEventType.goal &&
            e.side == side &&
            e.minute <= minute,
      )
      .length;

  int penaltyGoals(Side side) =>
      penalties.where((kick) => kick.side == side && kick.scored).length;

  /// Null after a draw, which only a final does not allow.
  Side? get winner {
    final home = goals(Side.home) * 100 + penaltyGoals(Side.home);
    final away = goals(Side.away) * 100 + penaltyGoals(Side.away);
    return home == away
        ? null
        : home > away
        ? Side.home
        : Side.away;
  }

  /// For the match history: the goals, not the other events. The recording
  /// is far too large to keep on a phone.
  Map<String, dynamic> toJson() => {
    'goals': [
      for (final event in events)
        if (event.type == MatchEventType.goal) event.toJson(),
    ],
    'penalties': [for (final kick in penalties) kick.toJson()],
    'stats': stats,
    'star': star?.toJson(),
  };
}
