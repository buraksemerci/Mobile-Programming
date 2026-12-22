import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/player_card.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  test('player data is complete and unique', () {
    expect(players.length, inInclusiveRange(150, 200));
    expect(players.map((p) => p.id).toSet(), hasLength(players.length));
    expect(players.map((p) => p.name).toSet(), hasLength(players.length));
  });

  test('the bands of the tiers overlap, but a bronze is never a star', () {
    int edge(CardTier tier, int Function(int, int) pick) =>
        players.where((p) => p.tier == tier).map((p) => p.overall).reduce(pick);
    expect(edge(CardTier.bronze, max), greaterThan(edge(CardTier.silver, min)));
    expect(edge(CardTier.silver, max), greaterThan(edge(CardTier.gold, min)));
    expect(edge(CardTier.bronze, max), lessThanOrEqualTo(80));
    expect(edge(CardTier.gold, min), greaterThan(80));
  });

  test('every pool follows the line and tier limits', () {
    for (var seed = 0; seed < 4000; seed++) {
      final isFinal = seed.isOdd;
      final pool = generatePool(players, seed, isFinal: isFinal);
      expect(pool.toSet(), hasLength(isFinal ? 18 : 16));
      for (final line in PitchLine.values) {
        final count = pool.where((p) => p.position.line == line).length;
        expect(
          count,
          isFinal ? inInclusiveRange(5, 7) : inInclusiveRange(4, 6),
        );
      }
      int tier(CardTier t) => pool.where((p) => p.tier == t).length;
      expect(tier(CardTier.gold), inInclusiveRange(3, 4));
      expect(tier(CardTier.silver), inInclusiveRange(7, 9));
      expect(tier(CardTier.bronze), inInclusiveRange(5, 6));
    }
  });

  test('the same seed gives the same pool', () {
    expect(generatePool(players, 7), generatePool(players, 7));
    expect(generatePool(players, 7), isNot(generatePool(players, 8)));
  });
}
