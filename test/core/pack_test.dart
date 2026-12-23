import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/formation.dart';
import 'package:football_blind_draft/core/models/keeper_boost.dart';
import 'package:football_blind_draft/core/models/pack.dart';
import 'package:football_blind_draft/core/models/tactic.dart';
import 'package:football_blind_draft/core/models/team_plan.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  Future<GameStore> createStore() async {
    SharedPreferences.setMockInitialValues({});
    return GameStore(await SharedPreferences.getInstance());
  }

  test('packs are drawn by their odds, and full boosts stay out', () {
    final random = Random(3);
    final taps = <int, int>{};
    for (var i = 0; i < 4000; i++) {
      final pack = Pack.draw(random, isFull: (boost) => boost.id == 'wall');
      taps.update(pack.rises.length, (n) => n + 1, ifAbsent: () => 1);
      expect(pack.boostId, isNot('wall'));
      final expected = switch (pack.rarity) {
        Rarity.common || Rarity.rare => Rarity.common,
        Rarity.epic => Rarity.rare,
        Rarity.legendary => Rarity.legendary,
      };
      expect(KeeperBoost.byId(pack.boostId).rarity, expected);
    }
    expect(taps[1]! / 4000, closeTo(.6, .03));
    expect(taps[3]! / 4000, closeTo(.1, .02));
    // Everything at its highest: still a pack.
    expect(Pack.draw(random, isFull: (_) => true).count, greaterThan(0));
  });

  test('ten common, seven rare and three legendary boosts', () {
    int count(Rarity rarity) =>
        keeperBoosts.where((boost) => boost.rarity == rarity).length;
    expect([Rarity.common, Rarity.rare, Rarity.legendary].map(count), [
      10,
      7,
      3,
    ]);
  });

  test('one pack waits at a time, also after a restart', () async {
    final store = await createStore();
    const pack = Pack(rises: [true, false], boostId: 'wall', count: 3);
    for (var i = 0; i < Pack.slots; i++) {
      expect(store.addPack(Pack.fromJson(pack.toJson())), isTrue);
    }
    expect(store.addPack(pack), isFalse);

    final now = DateTime(2026, 12, 23, 10);
    expect(store.packs.first.isReady(now), isFalse);
    expect(store.startPack(store.packs.first, now), isTrue);
    expect(store.startPack(store.packs.last, now), isFalse);

    final again = GameStore(await SharedPreferences.getInstance());
    final later = now.add(const Duration(hours: 3));
    expect(again.packs.first.isWaiting(now), isTrue);
    expect(again.packs.first.isReady(later), isTrue);
    expect(again.startPack(again.packs.last, later), isTrue);
  });

  test('cards unlock a boost, raise it and count in the match', () async {
    final store = await createStore();
    final boost = KeeperBoost.byId('wall');
    store.addPack(const Pack(rises: [true], boostId: 'wall', count: 4));
    store.openPack(store.packs.single);
    expect((store.isUnlocked(boost), store.cards(boost)), (true, 3));
    store
      ..upgrade(boost)
      ..upgrade(boost);
    expect((store.level(boost), store.cards(boost)), (2, 0));
    await store.saveBoosts(['wall']);
    expect(store.boostLevels, {'wall': 2});

    final sent = TeamPlan(
      formation: Formation.f231,
      lineup: players.take(Formation.teamSize).toList(),
      tactic: Tactic.press,
      boostIds: store.boostIds,
      boostLevels: store.boostLevels,
    );
    final plan = TeamPlan.fromJson(Map<String, dynamic>.from(sent.toJson()));
    expect(plan.boosts.first.score, closeTo(.7 * 1.25, 1e-9));
  });
}
