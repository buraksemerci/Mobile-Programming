import '../models/side.dart';
import '../models/team_plan.dart';
import 'engine/match_engine.dart';
import 'match_result.dart';

/// One match from kick-off to the final whistle, in the two steps that both
/// phones take: the first half with the first plans, the rest with the plans
/// of half time. Both phones run their own copy and see the same match.
class MatchRun {
  MatchRun(this.before, int seed, {this.isFinal = false})
    : _engine = MatchEngine(before, seed);

  final Map<Side, TeamPlan> before;
  final bool isFinal;
  final MatchEngine _engine;
  final _periods = <Recording>[];
  final _events = <MatchEvent>[];

  MatchResult firstHalf() {
    _periods.add(_engine.play());
    _events
      ..add(const MatchEvent(1, MatchEventType.kickOff))
      ..addAll(_convert(_periods.last))
      ..add(const MatchEvent(45, MatchEventType.halfTime));
    return _result();
  }

  /// Without [hasShootout] a level match has no winner yet: the players take
  /// the kicks themselves.
  MatchResult secondHalf(Map<Side, TeamPlan> after, {bool hasShootout = true}) {
    for (final side in Side.values) {
      final off = [
        for (final card in before[side]!.lineup)
          if (!after[side]!.lineup.contains(card)) card,
      ];
      final on = [
        for (final card in after[side]!.lineup)
          if (!before[side]!.lineup.contains(card)) card,
      ];
      for (final (i, card) in on.indexed) {
        _events.add(
          MatchEvent(
            46,
            MatchEventType.substitution,
            side: side,
            playerId: card.id,
            assistId: off[i].id,
          ),
        );
      }
    }
    _engine.secondHalf(after);
    _periods.add(_engine.play());
    _events.addAll(_convert(_periods.last));
    var penalties = const <PenaltyKick>[];
    if (isFinal && _engine.score[0] == _engine.score[1]) {
      _events.add(const MatchEvent(90, MatchEventType.extraTime));
      _engine.extraTime();
      _periods.add(_engine.play());
      _events.addAll(_convert(_periods.last));
      _events.add(const MatchEvent(120, MatchEventType.fullTime));
      if (hasShootout && _engine.score[0] == _engine.score[1]) {
        penalties = [
          for (final (side, id, scored) in _engine.shootout())
            PenaltyKick(side, id, scored: scored),
        ];
      }
    } else {
      _events.add(const MatchEvent(90, MatchEventType.fullTime));
    }
    return _result(penalties: penalties, isOver: true);
  }

  MatchResult _result({
    List<PenaltyKick> penalties = const [],
    bool isOver = false,
  }) {
    final e = _engine;
    final held = e.possession[0] + e.possession[1];
    final home = held == 0 ? 50 : (100 * e.possession[0] / held).round();
    final best = e.best();
    final p = best.player;
    return MatchResult(
      events: List.unmodifiable(_events),
      penalties: penalties,
      periods: List.unmodifiable(_periods),
      stats: {
        for (final MapEntry(:key, :value) in e.stats.entries) key: [...value],
        'possession': [home, 100 - home],
      },
      strength: e.strength(),
      star: isOver
          ? StarPlayer(
              id: p.id,
              side: p.side,
              rating: best.rating,
              goals: p.goals,
              assists: p.assists,
              tackles: p.tackles,
              saves: p.saves,
            )
          : null,
    );
  }

  List<MatchEvent> _convert(Recording recording) => [
    for (final e in recording.events)
      MatchEvent(
        e.minute,
        MatchEventType.values.byName(e.kind.name),
        extra: e.extra,
        side: e.side,
        playerId: e.player < 0 ? null : _engine.players[e.player].id,
        assistId: e.assist == null ? null : _engine.players[e.assist!].id,
        isOwnGoal: e.ownGoal,
      ),
  ];
}
