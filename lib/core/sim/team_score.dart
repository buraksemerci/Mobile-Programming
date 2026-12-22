import 'dart:math';

import '../models/formation.dart';
import '../models/player_card.dart';
import '../models/tactic.dart';
import '../models/team_plan.dart';
import 'chemistry.dart';

const _neighbours = {
  // A full back can play on either wing.
  {Position.lw, Position.lb},
  {Position.lw, Position.rb},
  {Position.rw, Position.lb},
  {Position.rw, Position.rb},
  {Position.cam, Position.st},
  {Position.cdm, Position.cb},
};

/// Overall points lost when a [natural] player fills [slot].
int positionPenalty(Position natural, Position slot) {
  if (natural == slot) return 0;
  final isNeighbour = _neighbours.any(
    (pair) => pair.contains(natural) && pair.contains(slot),
  );
  if (isNeighbour || natural.line == slot.line) return 3;
  return (natural.line.index - slot.line.index).abs() == 1 ? 8 : 15;
}

/// Overall points a tired player has lost: twenty when nothing is left.
int tiredPoints(double strength) => ((1 - strength) * 20).round();

/// How many players suit [tactic], 0 to [maxTacticFit]. Leaders suit any.
int tacticFit(Iterable<PlayerCard> lineup, Tactic tactic) => min(
  maxTacticFit,
  lineup
      .where(
        (card) => card.style == tactic.style || card.style == PlayStyle.leader,
      )
      .length,
);

const maxTacticFit = 4;

/// The tactic that suits a squad best.
Tactic bestTactic(Iterable<PlayerCard> squad) => Tactic.values.reduce(
  (a, b) => tacticFit(squad, b) > tacticFit(squad, a) ? b : a,
);

/// Every part of a team score, so the plan screen can show where it comes from.
class TeamScore {
  const TeamScore({
    required this.average,
    required this.bonds,
    required this.fit,
    required this.matchup,
    required this.keeper,
  });

  /// More bonds than this add nothing, so chemistry never outweighs the
  /// players themselves.
  static const maxBonds = 6;

  /// Points for each bond.
  static const bondWeight = 0.5;
  static const _fitWeight = 0.5;

  /// The most that chemistry and a fitting tactic add together.
  static const maxExtra = maxBonds * bondWeight + maxTacticFit * _fitWeight;

  /// What a tactic gains against the one it beats. Kept small: this is the
  /// only guess in the game.
  static const matchupWeight = 0.5;

  /// Average overall after position penalties.
  final double average;
  final int bonds;

  /// 0 to [maxTacticFit], how well the tactic suits the players.
  final int fit;

  /// 1, 0 or -1. Zero while the opponent's tactic is unknown.
  final int matchup;
  final double keeper;

  double get chemistry => min(bonds, maxBonds) * bondWeight;
  double get tactic => fit * _fitWeight + matchup * matchupWeight;
  double get total => average + chemistry + tactic + keeper;
}

/// [tired] holds the points tired players have lost.
TeamScore teamScore(
  TeamPlan plan, {
  Tactic? opponentTactic,
  Map<PlayerCard, int> tired = const {},
}) {
  var sum = 0;
  for (final (i, card) in plan.lineup.indexed) {
    sum +=
        card.overall -
        positionPenalty(card.position, plan.formation.slots[i]) -
        (tired[card] ?? 0);
  }
  return TeamScore(
    average: sum / plan.lineup.length,
    bonds: bondsOf(plan.formation, plan.lineup).length,
    fit: tacticFit(plan.lineup, plan.tactic),
    matchup: opponentTactic == null
        ? 0
        : plan.tactic.beats == opponentTactic
        ? 1
        : opponentTactic.beats == plan.tactic
        ? -1
        : 0,
    keeper: plan.boosts
        .where((b) => b.against == null || b.against == opponentTactic)
        .fold(0, (total, boost) => total + boost.score),
  );
}

/// Best players, formation and tactic of a squad. Used by the bot.
TeamPlan bestPlan(
  List<PlayerCard> squad, {
  List<String> boostIds = const [],
  Map<PlayerCard, int> tired = const {},
  bool isAllOut = false,
}) {
  int fresh(PlayerCard card) => card.overall - (tired[card] ?? 0);

  // The best players first, so a good plan is found early.
  final cards = [...squad]..sort((a, b) => fresh(b).compareTo(fresh(a)));
  final highest = fresh(cards.first);
  TeamPlan? best;
  var bestScore = double.negativeInfinity;

  void place(Formation formation, List<PlayerCard> placed, int sum) {
    if (placed.length == Formation.teamSize) {
      final plan = TeamPlan(
        formation: formation,
        lineup: placed,
        tactic: bestTactic(placed),
        boostIds: boostIds,
        isAllOut: isAllOut,
      );
      final TeamScore(:total, :keeper) = teamScore(plan, tired: tired);
      // The keeper is the same in every plan.
      final score = total - keeper;
      if (score > bestScore) {
        best = plan;
        bestScore = score;
      }
      return;
    }
    final slot = formation.slots[placed.length];
    final open = Formation.teamSize - placed.length - 1;
    for (final card in cards) {
      if (placed.contains(card)) continue;
      final next = sum + fresh(card) - positionPenalty(card.position, slot);
      // Not even the best players in every open slot could make up for it.
      final most =
          (next + open * highest) / Formation.teamSize + TeamScore.maxExtra;
      if (most > bestScore) {
        place(formation, [...placed, card], next);
      }
    }
  }

  for (final formation in Formation.values) {
    place(formation, const [], 0);
  }
  return best!;
}
