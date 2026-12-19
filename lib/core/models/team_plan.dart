import 'formation.dart';
import 'keeper_boost.dart';
import 'player_card.dart';
import 'tactic.dart';

/// What a player locks in at the end of the plan phase.
class TeamPlan {
  TeamPlan({
    required this.formation,
    required List<PlayerCard> lineup,
    required this.tactic,
    List<String> boostIds = const [],
  }) : lineup = List.unmodifiable(lineup),
       boostIds = List.unmodifiable(boostIds) {
    if (lineup.length != formation.slots.length ||
        lineup.toSet().length != lineup.length) {
      throw ArgumentError('A lineup needs six different players');
    }
    if (boostIds.length > KeeperBoost.equippedCount ||
        boostIds.toSet().length != boostIds.length) {
      throw ArgumentError('At most three different keeper boosts');
    }
  }

  factory TeamPlan.fromJson(Map<String, dynamic> json) => TeamPlan(
    formation: Formation.values.byName(json['formation'] as String),
    lineup: [
      for (final card in json['lineup'] as List)
        PlayerCard.fromJson(Map<String, dynamic>.from(card as Map)),
    ],
    tactic: Tactic.values.byName(json['tactic'] as String),
    boostIds: List<String>.from(json['boosts'] as List),
  );

  final Formation formation;

  /// `lineup[i]` plays in `formation.slots[i]`.
  final List<PlayerCard> lineup;
  final Tactic tactic;
  final List<String> boostIds;

  Iterable<KeeperBoost> get boosts => boostIds.map(KeeperBoost.byId);

  Map<String, dynamic> toJson() => {
    'formation': formation.name,
    'lineup': [for (final card in lineup) card.toJson()],
    'tactic': tactic.name,
    'boosts': boostIds,
  };
}
