import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/keeper.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/core/sim/penalty_duel.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';
import 'package:football_blind_draft/features/match/penalty_parts.dart';
import 'package:football_blind_draft/features/match/penalty_practice.dart';
import 'package:football_blind_draft/features/match/penalty_scene.dart';
import 'package:football_blind_draft/features/match/penalty_screen.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_app.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );
  final club = Club(
    name: 'Kuzey Boğaz SK',
    code: 'KBS',
    crest: starterCrests.first,
  );
  final field = find.byKey(const ValueKey('penalty-field'));

  PenaltyDuel duel(int seed) {
    final pool = generatePool(players, seed);
    return PenaltyDuel({
      Side.home: bestPlan([for (var i = 0; i < pool.length; i += 2) pool[i]]),
      Side.away: bestPlan([for (var i = 1; i < pool.length; i += 2) pool[i]]),
    }, seed);
  }

  void setSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  test('a swipe points at the part of the goal it goes to', () {
    for (final size in const [Size(402, 874), Size(360, 640)]) {
      for (final isTaker in [true, false]) {
        final layout = PenaltyLayout(size, EdgeInsets.zero, isTaker: isTaker);
        for (final zone in PenaltyZone.values) {
          expect(layout.zoneAt(layout.centreOf(zone)), zone);
          expect(layout.cellOf(zone).contains(layout.centreOf(zone)), isTrue);
        }
        expect(layout.aimOf(const Offset(5, 5)), isNull);
        expect(layout.goal.top, greaterThan(PenaltyLayout.rowsHeight));
        expect(layout.goal.bottom, lessThan(size.height - 91));
      }
      final taker = PenaltyLayout(size, EdgeInsets.zero, isTaker: true);
      expect(taker.aimOf(const Offset(-70, -170)), PenaltyZone.highLeft);
      expect(taker.aimOf(const Offset(70, -50)), PenaltyZone.lowRight);
    }
  });

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('swipes decide a series on a $name', (tester) async {
      setSize(tester, size);
      final series = duel(4), seen = <(Side, PenaltyZone)>[];
      List<PenaltyKick>? decided;
      var isOver = false;
      await tester.pumpWidget(
        testApp(
          PenaltyScreen(
            clubs: {Side.home: club, Side.away: botClubs.first},
            me: Side.home,
            duel: series,
            rivalZone: (mine) async {
              seen.add((series.side, mine));
              return PenaltyZone.lowMiddle;
            },
            onDecided: (kicks) => decided = kicks,
            onOver: () => isOver = true,
          ),
        ),
      );
      while (decided == null) {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(seen.length, series.kicks.length);
        // Up and to the right, whichever way I look.
        await tester.dragFrom(
          tester.getCenter(field),
          Offset(size.width * .22, -size.height * .2),
        );
        await tester.pump();
        expect(seen.length, series.kicks.length);
        for (var i = 0; i < 48; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (find.byType(PenaltyFinale).evaluate().isNotEmpty) break;
          if (series.kicks.length == seen.length &&
              tester.widget<PenaltyScene>(find.byType(PenaltyScene).last).t ==
                  null) {
            break;
          }
        }
      }
      for (final (side, zone) in seen) {
        expect(
          zone,
          side == Side.home ? PenaltyZone.highRight : PenaltyZone.highLeft,
        );
      }
      expect(isOver, isFalse);
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(PenaltyFinale), findsOneWidget);
      expect(isOver, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a player who does nothing loses no more than his kick', (
    tester,
  ) async {
    setSize(tester, const Size(402, 874));
    final series = duel(8);
    await tester.pumpWidget(
      testApp(
        PenaltyScreen(
          clubs: {Side.home: club, Side.away: botClubs.first},
          me: Side.home,
          duel: series,
          rivalZone: (_) async => PenaltyZone.values[Random(1).nextInt(6)],
          onOver: () {},
        ),
      ),
    );
    for (var i = 0; i < 3000 && !series.isOver; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(series.isOver, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('practice can start again and be left', (tester) async {
    setSize(tester, const Size(402, 874));
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    await store.found(const KeeperLook(name: 'Mert'), club);
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PenaltyPractice(
                  store: store,
                  players: players,
                  rival: botClubs.first,
                  seed: 2,
                ),
              ),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    for (var i = 0; i < 3000; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('REMATCH').evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('REMATCH'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(PenaltyFinale), findsNothing);
    expect(field, findsOneWidget);
    for (final (answer, stays) in [('NO', true), ('YES', false)]) {
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(answer));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(field, stays ? findsOneWidget : findsNothing);
    }
    expect(store.matches, isEmpty);
  });
}
