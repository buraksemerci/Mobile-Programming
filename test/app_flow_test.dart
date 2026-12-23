import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/features/plan/plan_controls.dart';
import 'package:football_blind_draft/app/app.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/keeper.dart';
import 'package:football_blind_draft/core/models/match_record.dart';
import 'package:football_blind_draft/core/models/pack.dart';
import 'package:football_blind_draft/features/draft/draft_screen.dart';
import 'package:football_blind_draft/features/draft/widgets.dart';
import 'package:football_blind_draft/features/home/home_screen.dart';
import 'package:football_blind_draft/features/home/play_ticket.dart';
import 'package:football_blind_draft/features/intro/intro_screen.dart';
import 'package:football_blind_draft/features/team/club_screen.dart'
    show suggestCode;
import 'package:football_blind_draft/features/match/result_screen.dart';
import 'package:football_blind_draft/features/pack/guide.dart';
import 'package:football_blind_draft/features/story/story_screen.dart';
import 'package:football_blind_draft/features/tutorial/coach.dart';
import 'package:football_blind_draft/features/tutorial/tutorial_screen.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  const keeper = KeeperLook(name: 'Emre Çelik', face: 'p003');
  final club = Club(
    name: 'Kuzey Boğaz SK',
    code: 'KBS',
    crest: starterCrests.first,
  );

  void useScreen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Runs the app in small steps until [finder] shows something.
  Future<void> until(
    WidgetTester tester,
    Finder finder, {
    int seconds = 60,
    Future<void> Function()? meanwhile,
  }) async {
    for (var i = 0; i < seconds * 10; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await meanwhile?.call();
      await tester.pump(const Duration(milliseconds: 100));
    }
    fail('Waited $seconds s for $finder');
  }

  Future<GameStore> openApp(
    WidgetTester tester,
    Map<String, Object> saved,
  ) async {
    SharedPreferences.setMockInitialValues(saved);
    final store = GameStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      FootballBlindDraftApp(players: players, store: store),
    );
    return store;
  }

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('first start on a $name: intro, story, first match, menu', (
      tester,
    ) async {
      useScreen(tester, size);
      final store = await openApp(tester, {});
      expect(find.byType(IntroScreen), findsOneWidget);
      await until(tester, find.byType(StoryScreen), seconds: 10);
      tester.widget<StoryScreen>(find.byType(StoryScreen)).onDone(keeper, club);
      await until(tester, find.byType(TutorialScreen), seconds: 2);
      expect((store.keeper!.name, store.club!.code), ('Emre Çelik', 'KBS'));
      await tester.pump(const Duration(milliseconds: 400));

      for (final (text, target) in [
        ('ONE CARD AT A TIME', null),
        ('BID FOR HIM', '+1'),
        ("NO ANSWER? HE'S YOURS", null),
        ('30 COINS FOR 8 PLAYERS', null),
        ('RED: YOUR RIVAL LEADS', null),
        ('JUMP OVER HIM', '+5'),
        ('NOT WORTH IT? JUST WAIT', null),
        ('NOBODY BID: FREE', null),
      ]) {
        await until(tester, find.text(text), seconds: 15);
        if (target == null) {
          await tester.tap(find.byType(Coach));
        } else {
          // The bids may still be on their way in.
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          // Outside the bright part nothing happens.
          await tester.tapAt(Offset(size.width / 2, size.height / 2));
          await tester.pump();
          expect(find.text(text), findsOneWidget);
          await tester.tap(find.text(target));
        }
        await tester.pump();
        expect(find.text(text), findsNothing);
      }

      await until(tester, find.text('SWAP THEM'), seconds: 20);
      await tester.pump(const Duration(milliseconds: 500));
      final wrong = [find.textContaining('CB −15'), find.text('ST −15')];
      final striker = tester.getCenter(wrong.last);
      await tester.tap(wrong.first);
      await tester.pump();
      // Every place now shows what the striker in defence would lose there.
      expect(find.text('ST'), findsWidgets);
      await tester.tapAt(striker);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('BRING THEM ON AT HALF TIME'), findsOneWidget);
      await tester.tap(find.byType(Coach));
      await tester.pump();
      expect(find.text('PICK WHAT SUITS YOUR TEAM'), findsOneWidget);
      await tester.tap(find.byType(Coach));
      await tester.pump();
      expect(find.text('LOCK IT IN'), findsOneWidget);
      await tester.tap(find.byType(ReadyButton));
      // The match plays by itself, faster and without its half time.
      await until(tester, find.byType(ResultScreen), seconds: 90);
      expect(store.isTutorialDone, isFalse);
      await until(tester, find.text('YOUR GIFT'), seconds: 6);
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.text('TO THE MENU'));
      await until(tester, find.byType(HomeScreen));
      expect(store.isTutorialDone, isTrue);
      expect(store.count(Outcome.win), 1);
      expect(store.packs.single.isFirst, isTrue);

      // The menu teaches on: open the pack, raise the boost, equip it.
      Future<void> touch() async {
        await until(tester, find.byType(Guide), seconds: 5);
        await tester.pump(const Duration(milliseconds: 400));
        final guide = tester.widget<Guide>(find.byType(Guide));
        await tester.tapAt(placeOnScreen(guide.target)!.center);
        await tester.pump();
      }

      await touch();
      for (var i = 0; i < 80; i++) {
        await tester.tapAt(size.center(Offset.zero));
        await tester.pump(const Duration(milliseconds: 100));
        if (store.packs.isEmpty) break;
      }
      expect(store.packs, isEmpty);
      for (var i = 0; i < 4; i++) {
        await touch();
      }
      expect(store.boostIds.first, Pack.first.boostId);
      expect(store.boostLevels, {Pack.first.boostId: 2});
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(Guide), findsNothing);
      expect(find.text('KUZEY BOĞAZ SK'), findsOneWidget);

      for (final tab in ['KEEPER', 'LEAGUE', 'PLAY']) {
        await tester.tap(find.text(tab).last);
        // The open tab's parts leave, the new tab's come in.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('skipping the first match leads to its pack, once', (
    tester,
  ) async {
    useScreen(tester, const Size(402, 874));
    final store = await openApp(tester, {});
    await store.found(keeper, club);
    await until(tester, find.byType(Coach), seconds: 10);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Skip'));
    await until(tester, find.byType(Guide), seconds: 5);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect((store.packs.length, store.matches.length), (1, 0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ticket opens a match', (tester) async {
    useScreen(tester, const Size(402, 874));
    final store = await openApp(tester, {'tutorialDone': true});
    await store.saveKeeper(keeper);
    await store.saveClub(club);
    await until(tester, find.byType(HomeScreen), seconds: 10);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.tap(find.byType(PlayTicket));
    await until(tester, find.byType(DraftScreen));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the tutorial is played again without the settings under it', (
    tester,
  ) async {
    useScreen(tester, const Size(402, 874));
    final store = await openApp(tester, {
      'tutorialDone': true,
      'language': 'en',
    });
    await store.saveKeeper(keeper);
    await store.saveClub(club);
    await until(tester, find.byType(HomeScreen), seconds: 10);
    Future<void> settle() async {
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await tester.tap(find.byTooltip('SETTINGS'));
    await settle();
    final title = find.text('SETTINGS');
    final isShown = tester.getRect(title);
    final screen = Offset.zero & const Size(402, 874);
    expect(screen.overlaps(isShown), isTrue);
    await tester.tap(find.text('PLAY THE TUTORIAL'));
    await until(tester, find.byType(TutorialScreen), seconds: 3);
    // Not a trace of the settings on the table.
    for (var i = 0; i < 8; i++) {
      expect(screen.overlaps(tester.getRect(title)), isFalse);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await until(tester, find.text('Skip'), seconds: 10);
    await tester.tap(find.text('Skip'));
    await settle();
    expect(find.byType(TutorialScreen), findsNothing);
    expect(tester.getRect(title), isShown);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a club from before the story starts over', (tester) async {
    useScreen(tester, const Size(402, 874));
    final store = await openApp(tester, {
      'tutorialDone': true,
      'boosts': ['calm_feet'],
    });
    await store.saveClub(botClubs.first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(CardBack), findsWidgets);
    await until(tester, find.byType(StoryScreen), seconds: 4);
    await store.found(keeper, club);
    expect((store.club!.code, store.isTutorialDone), ('KBS', false));
    expect(store.boostIds.first, 'safe_hands');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Turkish can be chosen in the settings', (tester) async {
    useScreen(tester, const Size(360, 640));
    final store = await openApp(tester, {
      'tutorialDone': true,
      'language': 'en',
    });
    await store.saveKeeper(keeper);
    await store.saveClub(botClubs.first);
    await until(tester, find.byType(HomeScreen), seconds: 10);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byTooltip('SETTINGS'));
    await tester.pump();
    // The menu goes to the edges, the settings come in.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Türkçe'));
    await tester.pump();
    await tester.pump();
    expect(find.text('AYARLAR'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byType(Switch).at(i));
      await tester.pump();
    }
    expect(store.language, 'tr');
    expect(
      (store.hasMusic, store.hasSound, store.hasVibration),
      (false, false, false),
    );
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('OYNA'), findsWidgets);
    for (final tab in ['KALECİ', 'LİG', 'OYNA']) {
      await tester.tap(find.text(tab).last);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    store.saveVibration(isOn: true);
    await tester.pumpWidget(const SizedBox());
  });

  test('club and matches survive a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = GameStore(preferences);
    await store.saveClub(botClubs.last);
    await store.finishTutorial();
    final again = GameStore(preferences);
    expect(again.club!.name, botClubs.last.name);
    expect(again.club!.crest, botClubs.last.crest);
    expect(again.isTutorialDone, isTrue);
  });

  test('a code is suggested from the name', () {
    expect(suggestCode('Kuzey Boğaz SK'), 'KBS');
    expect(suggestCode('izmir'), 'İZM');
    expect(suggestCode(''), '');
  });
}
