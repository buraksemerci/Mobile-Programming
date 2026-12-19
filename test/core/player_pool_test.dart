import 'dart:io';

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

  test('every pool follows the line and tier limits', () {
    for (var seed = 0; seed < 2000; seed++) {
      final pool = generatePool(players, seed);
      expect(pool.toSet(), hasLength(12));
      for (final line in PitchLine.values) {
        final count = pool.where((p) => p.position.line == line).length;
        expect(count, inInclusiveRange(3, 5));
      }
      int tier(CardTier t) => pool.where((p) => p.tier == t).length;
      expect(tier(CardTier.gold), inInclusiveRange(2, 3));
      expect(tier(CardTier.silver), inInclusiveRange(5, 6));
      expect(tier(CardTier.bronze), inInclusiveRange(3, 4));
    }
  });

  test('the same seed gives the same pool', () {
    expect(generatePool(players, 7), generatePool(players, 7));
    expect(generatePool(players, 7), isNot(generatePool(players, 8)));
  });
}
