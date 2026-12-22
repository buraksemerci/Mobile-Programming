import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/widgets/outcome_medal.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/match_record.dart';
import 'package:football_blind_draft/core/models/player_card.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/features/home/home_screen.dart';
import 'package:football_blind_draft/features/match/result_screen.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_app.dart';

void main() {
  Future<void> settle(WidgetTester tester, [int steps = 12]) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void useScreen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  final players = [
    for (final json in jsonDecode(
      File('assets/data/players.json').readAsStringSync(),
    ) as List)
      PlayerCard.fromJson(json as Map<String, dynamic>),
  ];

  MatchRecord match(Club opponent, {Side? mySide, MatchResult? result}) =>
      MatchRecord(
        opponent: opponent,
        goals: 2,
        conceded: 1,
        isWon: true,
        playedAt: DateTime(2026, 12, 22),
        mySide: mySide,
        result: result,
      );

  Future<GameStore> createStore(List<MatchRecord> oldestFirst) async {
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    await store.saveClub(botClubs.first);
    for (final match in oldestFirst) {
      await store.addMatch(match);
    }
    // As after the app was closed and opened again.
    return GameStore(await SharedPreferences.getInstance());
  }

  Future<void> openHome(
    WidgetTester tester,
    GameStore store,
    HomeTab tab,
  ) async {
    await tester.pumpWidget(
      testApp(
        HomeScreen(
          store: store,
          players: players,
          onPlay: () async {},
          onPractice: () async {},
          onFriend: null,
          onSettings: () async {},
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text(tab == HomeTab.club ? 'CLUB' : 'MATCHES').last);
    await settle(tester);
  }

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('only a match with details opens on a $name', (tester) async {
      useScreen(tester, size);
      final scorer = players.first;
      final store = await createStore([
        match(botClubs[1]),
        match(
          botClubs[2],
          mySide: Side.away,
          result: MatchResult(
            events: [
              for (final minute in [64, 84])
                MatchEvent(
                  minute,
                  MatchEventType.goal,
                  side: Side.away,
                  playerId: scorer.id,
                ),
              const MatchEvent(36, MatchEventType.goal, side: Side.home),
            ],
            stats: const {
              'shots': [3, 8],
              'possession': [47, 53],
            },
            star: StarPlayer(
              id: scorer.id,
              side: Side.away,
              rating: 9.5,
              goals: 2,
              assists: 0,
              tackles: 7,
              saves: 0,
            ),
          ),
        ),
      ]);
      await openHome(tester, store, HomeTab.matches);
      expect(find.byType(OutcomeMedal), findsNWidgets(2));
      expect(find.text('›'), findsOneWidget);

      // The old match is only a row.
      await tester.tap(find.byType(OutcomeMedal).last, warnIfMissed: false);
      await settle(tester);
      expect(find.byType(ResultScreen), findsNothing);

      await tester.tap(find.byType(OutcomeMedal).first);
      await settle(tester, 50);
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.text('9.5'), findsWidgets);
      expect(find.textContaining("64' 84'"), findsOneWidget);
      expect(find.text('REMATCH'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('CLOSE'));
      await settle(tester);
      expect(find.byType(ResultScreen), findsNothing);
      expect(find.byType(OutcomeMedal), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the club shows its numbers on a $name', (tester) async {
      useScreen(tester, size);
      final store = await createStore([match(botClubs[1])]);
      await openHome(tester, store, HomeTab.club);
      expect(find.text('GOALS / MATCH'), findsOneWidget);
      expect(find.text('2.0'), findsWidgets);
      expect(find.text('2–1'), findsWidgets);
      expect(find.byType(OutcomeMedal), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a new club shows no second bar', (tester) async {
    useScreen(tester, const Size(402, 874));
    await openHome(tester, await createStore([]), HomeTab.club);
    expect(find.text('PLAYED'), findsOneWidget);
    expect(find.text('GOALS / MATCH'), findsNothing);
    expect(find.byType(OutcomeMedal), findsNothing);
  });
}
