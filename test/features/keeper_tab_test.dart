import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/stage.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/keeper_boost.dart';
import 'package:football_blind_draft/core/models/match_record.dart';
import 'package:football_blind_draft/features/home/home_screen.dart';
import 'package:football_blind_draft/features/keeper/keeper_tab.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_app.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void useScreen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<GameStore> createStore([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    final store = GameStore(await SharedPreferences.getInstance());
    await store.saveClub(botClubs.first);
    return store;
  }

  MatchRecord match({required bool isWon}) => MatchRecord(
    opponent: botClubs.last,
    goals: isWon ? 2 : 0,
    conceded: 1,
    isWon: isWon,
    playedAt: DateTime(2026, 12, 22),
  );

  test('new club defaults to safe_hands, sweeper, spot_reader', () async {
    final store = await createStore();
    final ids = store.boostIds;
    expect(ids, ['safe_hands', 'sweeper', 'spot_reader']);
    // Returned list is a mutable copy.
    ids[0] = 'calm_feet';
    expect(store.boostIds, ['safe_hands', 'sweeper', 'spot_reader']);
  });

  test('invalid, locked and duplicate saved boosts are cleaned up', () async {
    final store = await createStore({
      'boosts': ['club_legend', 'nonsense', 'calm_feet', 'calm_feet'],
    });
    expect(store.boostIds, ['calm_feet', 'safe_hands', 'sweeper']);
  });

  test('saved boost order survives a new GameStore', () async {
    final store = await createStore();
    await store.saveBoosts(['calm_feet', 'spot_reader', 'safe_hands']);

    final again = GameStore(await SharedPreferences.getInstance());
    expect(again.boostIds, ['calm_feet', 'spot_reader', 'safe_hands']);
  });

  test('unlocks start at 4, then cat_reflexes after 3 matches and first_win after a win', () async {
    final store = await createStore();
    expect(keeperBoosts.where(store.isUnlocked).length, 4);
    expect(store.isUnlocked(KeeperBoost.byId('cat_reflexes')), isFalse);
    expect(store.isUnlocked(KeeperBoost.byId('first_win')), isFalse);

    await store.addMatch(match(isWon: false));
    await store.addMatch(match(isWon: false));
    expect(store.isUnlocked(KeeperBoost.byId('cat_reflexes')), isFalse);

    await store.addMatch(match(isWon: false));
    expect(store.isUnlocked(KeeperBoost.byId('cat_reflexes')), isTrue);
    expect(store.isUnlocked(KeeperBoost.byId('first_win')), isFalse);

    await store.addMatch(match(isWon: true));
    expect(store.isUnlocked(KeeperBoost.byId('first_win')), isTrue);
  });

  test('keeperPoints rounds score times four', () {
    expect(KeeperBoost.byId('safe_hands').keeperPoints, 1);
    expect(KeeperBoost.byId('cat_reflexes').keeperPoints, 1);
    expect(KeeperBoost.byId('fingertips').keeperPoints, 2);
    expect(KeeperBoost.byId('sweeper').keeperPoints, 2);
    expect(KeeperBoost.byId('press_breaker').keeperPoints, 3);
    expect(KeeperBoost.byId('spot_reader').keeperPoints, 0);
  });

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('selecting boosts and ignoring locked ones on a $name', (
      tester,
    ) async {
      useScreen(tester, size);
      final store = await createStore();
      await tester.pumpWidget(
        testApp(
          Scaffold(
            body: Stage(
              child: ListenableBuilder(
                listenable: store,
                builder: (_, _) => KeeperTab(store: store),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await settle(tester);
      expect(tester.takeException(), isNull);

      // Only the open slot changes, and it stays open.
      await tester.tap(find.byKey(const ValueKey('calm_feet')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(store.boostIds, ['calm_feet', 'sweeper', 'spot_reader']);
      await tester.tap(find.byKey(const ValueKey('safe_hands')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(store.boostIds, ['safe_hands', 'sweeper', 'spot_reader']);
      await tester.tap(find.byKey(const ValueKey('calm_feet')));
      await tester.pump(const Duration(milliseconds: 200));

      // Locked cat_reflexes changes nothing.
      await tester.tap(find.byKey(const ValueKey('cat_reflexes')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(store.boostIds, ['calm_feet', 'sweeper', 'spot_reader']);

      // Tapping an equipped boost opens its slot without removing it.
      await tester.tap(find.byKey(const ValueKey('sweeper')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(store.boostIds, ['calm_feet', 'sweeper', 'spot_reader']);

      // Tap slot-2 and equip safe_hands into it.
      await tester.tap(find.byKey(const ValueKey('slot-2')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const ValueKey('safe_hands')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(store.boostIds, ['calm_feet', 'sweeper', 'safe_hands']);

      // Turn every page to make sure nothing overflows.
      for (var i = 0; i < 3; i++) {
        await tester.fling(find.byType(PageView), const Offset(-300, 0), 900);
        await settle(tester);
      }
      expect(find.byKey(const ValueKey('club_legend')), findsOneWidget);
      expect(find.text('0/25'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the keeper has a tab of its own', (tester) async {
    useScreen(tester, const Size(402, 874));
    final store = await createStore();
    await tester.pumpWidget(
      testApp(
        HomeScreen(
          store: store,
          onPlay: () async {},
          onPractice: () async {},
          onFriend: null,
          onSettings: () async {},
        ),
      ),
    );
    await tester.pump();
    await settle(tester);

    await tester.tap(find.text('KEEPER'));
    await settle(tester);
    expect(find.byType(KeeperTab), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calm_feet')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('CALM FEET'), findsWidgets);
    await tester.tap(find.text('PLAY').last);
    await settle(tester);

    expect(find.byType(KeeperTab), findsNothing);
    expect(store.boostIds, ['calm_feet', 'sweeper', 'spot_reader']);
    expect(tester.takeException(), isNull);
  });
}
