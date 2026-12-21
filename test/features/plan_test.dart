import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/formation.dart';
import 'package:football_blind_draft/core/models/player_card.dart';
import 'package:football_blind_draft/core/models/tactic.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';
import 'package:football_blind_draft/features/plan/plan_screen.dart';
import 'package:football_blind_draft/features/plan/plan_layout.dart';
import 'package:football_blind_draft/features/plan/plan_view_model.dart';

import '../test_app.dart';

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

  test('the best six start and the substitutes can come on', () {
    final squad = parsePlayers(
      File('assets/data/players.json').readAsStringSync(),
    ).take(8).toList();
    final plan = PlanViewModel(PlanViewModel.inOrder(squad));
    final bench = plan.squad.skip(6).toList();
    for (final card in plan.lineup) {
      for (final other in bench) {
        expect(card.overall, greaterThanOrEqualTo(other.overall));
      }
    }
    expect(plan.tired(0), 0);
    plan
      ..startHalfTime({for (final card in plan.lineup) card.id: .5})
      ..tap(0)
      ..tap(6);
    expect(plan.plan.lineup.first, bench.first);
    expect((plan.tired(0), plan.tired(6) > 0), (0, true));
  });

  test('a formation puts everyone where he loses least', () {
    final players = parsePlayers(
      File('assets/data/players.json').readAsStringSync(),
    );
    PlayerCard at(Position position) =>
        players.firstWhere((card) => card.position == position);
    final plan = PlanViewModel([
      at(Position.st),
      at(Position.cb),
      at(Position.cam),
      at(Position.cdm),
      at(Position.rb),
      at(Position.lb),
    ])..formation = Formation.f321;
    expect(plan.isEveryoneInPlace, isTrue);

    // What the player changes himself is still there when he comes back.
    plan.swap(0, 5);
    final mine = plan.lineup;
    plan
      ..formation = Formation.f222
      ..formation = Formation.f321;
    expect(plan.lineup, mine);
  });

  testWidgets('the arrows change formation and tactic', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final squad = parsePlayers(
      File('assets/data/players.json').readAsStringSync(),
    ).take(8).toList();
    final plan = PlanViewModel(PlanViewModel.inOrder(squad))
      ..tactic = Tactic.press;
    await tester.pumpWidget(
      testApp(
        PlanScreen(
          viewModel: plan,
          club: botClubs.first,
          rival: botClubs.last,
          rivalSquad: squad,
          onReady: (_) {},
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('formation-next')));
    await tester.pump(const Duration(seconds: 1));
    expect(plan.formation, Formation.f321);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('formation-previous')));
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(plan.formation, Formation.f312);
    await tester.tap(find.byKey(const ValueKey('tactic-next')));
    await tester.pump(const Duration(seconds: 1));
    expect(plan.tactic, Tactic.possession);
    await tester.pumpAndSettle();
    final TeamScore(:average, :chemistry, :tactic) = plan.score;
    expect(
      // Outlined: the number is written twice, its outline and its fill.
      find.text((average + chemistry + tactic).toStringAsFixed(1)),
      findsNWidgets(2),
    );
  });

  test('no card on the pitch covers another', () {
    const size = Size(393, 744);
    for (final (formation, substitutes) in [
      for (final formation in Formation.values) ...[
        (formation, 2),
        (formation, 3),
      ],
    ]) {
      final layout = PlanLayout(size, substitutes: substitutes);
      final cards = [
        layout.keeper,
        for (var slot = 0; slot < 6 + substitutes; slot++)
          layout.slot(formation, slot),
      ];
      for (final (i, card) in cards.indexed) {
        expect(card.left, greaterThanOrEqualTo(0));
        expect(card.right, lessThanOrEqualTo(size.width));
        expect(card.overlaps(layout.formations), isFalse);
        expect(card.overlaps(layout.tactics), isFalse);
        for (final part in layout.teamParts) {
          expect(card.overlaps(part), isFalse, reason: formation.label);
        }
        for (final other in cards.skip(i + 1)) {
          expect(card.overlaps(other), isFalse, reason: formation.label);
        }
      }
    }
  });
}
