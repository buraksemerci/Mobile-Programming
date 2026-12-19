import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/app.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/features/draft/draft_screen.dart';
import 'package:football_blind_draft/features/draft/widgets.dart';
import 'package:football_blind_draft/features/home/home_screen.dart';
import 'package:football_blind_draft/features/home/play_ticket.dart';
import 'package:football_blind_draft/features/intro/intro_screen.dart';
import 'package:football_blind_draft/features/team/club_screen.dart';
import 'package:football_blind_draft/features/tutorial/coach.dart';
import 'package:football_blind_draft/features/tutorial/tutorial_screen.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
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
    testWidgets('first start on a $name: intro, tutorial, club, menu', (
      tester,
    ) async {
      useScreen(tester, size);
      final store = await openApp(tester, {});
      expect(find.byType(IntroScreen), findsOneWidget);
      await until(tester, find.byType(TutorialScreen), seconds: 10);
      await tester.pump(const Duration(milliseconds: 400));

      for (final (text, target) in [
        ('ONE CARD AT A TIME', null),
        ('BID FOR HIM', '+1'),
        ("NO ANSWER? HE'S YOURS", null),
        ('30 COINS FOR 6 PLAYERS', null),
        ('RED: YOUR RIVAL LEADS', null),
        ('JUMP OVER HIM', '+5'),
        ('NOT WORTH IT? JUST WAIT', null),
        ('NOBODY BID: FREE', null),
      ]) {
        await until(tester, find.text(text), seconds: 15);
        if (target == null) {
          await tester.tap(find.byType(Coach));
        } else {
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
      await tester.tap(wrong.first);
      await tester.pump();
      await tester.tap(wrong.last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('EACH ONE BEATS THE NEXT'), findsOneWidget);
      await tester.tap(find.byType(Coach));
      await tester.pump();
      expect(find.text('LOCK IT IN'), findsOneWidget);
      await tester.tap(find.text('Ready'));
      await until(tester, find.byType(ClubScreen));
      await tester.pump(const Duration(milliseconds: 500));
      expect(store.isTutorialDone, isTrue);

      await tester.enterText(find.byType(TextField).first, 'Kuzey Boğaz SK');
      await tester.pump();
      await tester.tap(find.text('Save club'));
      await until(tester, find.byType(HomeScreen));
      await tester.pump(const Duration(milliseconds: 500));
      expect(store.club!.code, 'KBS');
      expect(find.text('KUZEY BOĞAZ SK'), findsOneWidget);

      for (final tab in ['CLUB', 'MATCHES', 'RULES', 'PLAY']) {
        await tester.tap(find.text(tab).last);
        await tester.pump();
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the ticket opens a match', (tester) async {
    useScreen(tester, const Size(402, 874));
    final club = Club(
      name: 'Kuzey Boğaz SK',
      code: 'KBS',
      crest: starterCrests.first,
    );
    final store = await openApp(tester, {'tutorialDone': true});
    await store.saveClub(club);
    await until(tester, find.byType(HomeScreen), seconds: 10);
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byType(PlayTicket));
    await until(tester, find.byType(DraftScreen));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('later starts show the short splash', (tester) async {
    useScreen(tester, const Size(402, 874));
    await openApp(tester, {'tutorialDone': true});
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(CardBack), findsWidgets);
    await until(tester, find.byType(ClubScreen), seconds: 4);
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
