import 'dart:convert';
import 'dart:math';

import '../models/player_card.dart';

const draftPoolSize = 12;

List<PlayerCard> parsePlayers(String source) => [
  for (final json in jsonDecode(source) as List)
    PlayerCard.fromJson(json as Map<String, dynamic>),
];

/// Draws the 12 cards of a draft: 3-5 per pitch line, 2-3 gold, 5-6 silver
/// and 3-4 bronze. The same [seed] always gives the same pool.
List<PlayerCard> generatePool(List<PlayerCard> players, int seed) {
  final random = Random(seed);

  const lineMixes = [
    [4, 4, 4],
    [3, 4, 5],
    [3, 5, 4],
    [4, 3, 5],
    [4, 5, 3],
    [5, 3, 4],
    [5, 4, 3],
  ];
  const tierMixes = [
    [2, 6, 4],
    [3, 5, 4],
    [3, 6, 3],
  ];
  final lineMix = lineMixes[random.nextInt(lineMixes.length)];
  final tierMix = tierMixes[random.nextInt(tierMixes.length)];

  final tiers = [
    for (final tier in CardTier.values)
      for (var i = 0; i < tierMix[tier.index]; i++) tier,
  ]..shuffle(random);

  final pool = <PlayerCard>[];
  for (final line in PitchLine.values) {
    for (var i = 0; i < lineMix[line.index]; i++) {
      final tier = tiers.removeLast();
      final candidates = [
        for (final card in players)
          if (card.position.line == line &&
              card.tier == tier &&
              !pool.contains(card))
            card,
      ];
      if (candidates.isEmpty) {
        throw StateError('No ${tier.name} player left for ${line.name}');
      }
      pool.add(candidates[random.nextInt(candidates.length)]);
    }
  }
  return pool..shuffle(random);
}
