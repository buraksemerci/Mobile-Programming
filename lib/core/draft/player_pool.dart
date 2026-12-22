import 'dart:convert';
import 'dart:math';

import '../models/player_card.dart';

/// Cards in a draft; each club gets half of them.
const draftPoolSize = 16;
const finalPoolSize = 18;

List<PlayerCard> parsePlayers(String source) => [
  for (final json in jsonDecode(source) as List)
    PlayerCard.fromJson(json as Map<String, dynamic>),
];

/// How many cards of each pitch line and of each tier a draft may have.
const _mixes = {
  draftPoolSize: (
    lines: [
      [5, 5, 6],
      [5, 6, 5],
      [6, 5, 5],
      [4, 6, 6],
      [6, 4, 6],
      [6, 6, 4],
    ],
    tiers: [
      [3, 7, 6],
      [3, 8, 5],
      [4, 7, 5],
    ],
  ),
  finalPoolSize: (
    lines: [
      [6, 6, 6],
      [5, 6, 7],
      [5, 7, 6],
      [6, 5, 7],
      [6, 7, 5],
      [7, 5, 6],
      [7, 6, 5],
    ],
    tiers: [
      [3, 9, 6],
      [4, 8, 6],
      [4, 9, 5],
    ],
  ),
};

/// Draws the cards of a draft. The same [seed] always gives the same pool.
List<PlayerCard> generatePool(
  List<PlayerCard> players,
  int seed, {
  bool isFinal = false,
}) {
  final random = Random(seed);
  final (lines: lineMixes, tiers: tierMixes) =
      _mixes[isFinal ? finalPoolSize : draftPoolSize]!;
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
