import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/formation.dart';
import 'package:football_blind_draft/features/plan/plan_layout.dart';
import 'package:football_blind_draft/features/plan/plan_view_model.dart';

void main() {
  test('two taps swap two players', () {
    final squad = parsePlayers(
      File('assets/data/players.json').readAsStringSync(),
    ).take(6).toList();
    final plan = PlanViewModel(squad)
      ..tap(0)
      ..tap(5);
    expect(plan.lineup.first, squad.last);
    expect(plan.lineup.last, squad.first);
    expect(plan.selected, isNull);
  });

  test('no card on the pitch covers another', () {
    const size = Size(393, 744);
    const layout = PlanLayout(size);
    for (final formation in Formation.values) {
      final cards = [
        layout.keeper,
        for (var slot = 0; slot < 6; slot++) layout.slot(formation, slot),
      ];
      for (final (i, card) in cards.indexed) {
        expect(card.left, greaterThanOrEqualTo(0));
        expect(card.right, lessThanOrEqualTo(size.width));
        expect(card.overlaps(layout.formations), isFalse);
        expect(card.overlaps(layout.tactics), isFalse);
        for (final other in cards.skip(i + 1)) {
          expect(card.overlaps(other), isFalse, reason: formation.label);
        }
      }
    }
  });
}
