import '../models/formation.dart';
import '../models/player_card.dart';
import '../models/tactic.dart';
import '../models/team_plan.dart';

const _neighbours = {
  {Position.wg, Position.fb},
  {Position.am, Position.st},
  {Position.dm, Position.cb},
};

/// Overall points lost when a [natural] player fills [slot].
int positionPenalty(Position natural, FormationSlot slot) {
  int penalty(Position target) {
    if (natural == target) return 0;
    final isNeighbour = _neighbours.any(
      (pair) => pair.contains(natural) && pair.contains(target),
    );
    if (isNeighbour || natural.line == target.line) return 3;
    return (natural.line.index - target.line.index).abs() == 1 ? 8 : 15;
  }

  return slot.natural.map(penalty).reduce((a, b) => a < b ? a : b);
}

/// Chemistry points (0-3) of each lineup slot: natural position, a linked
/// neighbour with a fitting style, and the style the slot asks for.
List<int> chemistryPoints(Formation formation, List<PlayerCard> lineup) => [
  for (var i = 0; i < lineup.length; i++)
    (formation.slots[i].natural.contains(lineup[i].position) ? 1 : 0) +
        (formation.links.any(
              (link) =>
                  (link.$1 == i || link.$2 == i) &&
                  lineup[link.$1].style.fitsWith(lineup[link.$2].style),
            )
            ? 1
            : 0) +
        (lineup[i].style == formation.slots[i].wantedStyle ? 1 : 0),
];

/// Every part of a team score, so the plan screen can show where it comes from.
class TeamScore {
  const TeamScore({
    required this.average,
    required this.chemistryPoints,
    required this.tactic,
    required this.keeper,
  });

  static const maxChemistryPoints = 18;

  /// Average overall after position penalties.
  final double average;

  /// 0-18, worth 0 to +4.
  final int chemistryPoints;

  /// +1.5, 0 or -1.5. Zero while the opponent's tactic is unknown.
  final double tactic;
  final double keeper;

  double get chemistry => chemistryPoints / maxChemistryPoints * 4;
  double get total => average + chemistry + tactic + keeper;
}

TeamScore teamScore(TeamPlan plan, {Tactic? opponentTactic}) {
  var sum = 0;
  for (var i = 0; i < plan.lineup.length; i++) {
    final card = plan.lineup[i];
    sum +=
        card.overall - positionPenalty(card.position, plan.formation.slots[i]);
  }
  return TeamScore(
    average: sum / plan.lineup.length,
    chemistryPoints: chemistryPoints(
      plan.formation,
      plan.lineup,
    ).fold(0, (a, b) => a + b),
    tactic: opponentTactic == null
        ? 0
        : plan.tactic.beats == opponentTactic
        ? 1.5
        : opponentTactic.beats == plan.tactic
        ? -1.5
        : 0,
    keeper: plan.boosts
        .where((b) => b.against == null || b.against == opponentTactic)
        .fold(0, (total, boost) => total + boost.score),
  );
}

/// Best formation and line-up for a squad. Used by the bot and when a player
/// runs out of planning time.
TeamPlan bestPlan(
  List<PlayerCard> squad, {
  Tactic tactic = Tactic.press,
  List<String> boostIds = const [],
}) {
  TeamPlan? best;
  var bestScore = double.negativeInfinity;

  void place(Formation formation, List<PlayerCard> placed) {
    if (placed.length == squad.length) {
      final plan = TeamPlan(
        formation: formation,
        lineup: placed,
        tactic: tactic,
        boostIds: boostIds,
      );
      final score = teamScore(plan).total;
      if (score > bestScore) {
        best = plan;
        bestScore = score;
      }
      return;
    }
    for (final card in squad) {
      if (!placed.contains(card)) place(formation, [...placed, card]);
    }
  }

  for (final formation in Formation.values) {
    place(formation, const []);
  }
  return best!;
}
