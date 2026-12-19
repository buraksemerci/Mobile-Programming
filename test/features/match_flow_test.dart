import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/theme.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/features/match/match_flow.dart';
import 'package:football_blind_draft/features/match/match_screen.dart';
import 'package:football_blind_draft/features/match/result_screen.dart';
import 'package:football_blind_draft/features/plan/plan_screen.dart';
import 'package:football_blind_draft/services/bot_match_room.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );
  final club = Club(
    name: 'Kuzey Boğaz SK',
    code: 'KBS',
    crest: starterCrests.first,
  );

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('a match runs to the result by itself on a $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final store = GameStore(await SharedPreferences.getInstance());
      await store.saveClub(club);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MatchFlow(
            store: store,
            rival: botClubs.first,
            onAgain: () {},
            createRoom: () => BotMatchRoom(
              players: players,
              clubs: {Side.home: club, Side.away: botClubs.first},
              random: Random(5),
              clock: () => tester.binding.clock.now().millisecondsSinceEpoch,
            ),
          ),
        ),
      );

      // Nobody touches the phone: every stage has to end on its own.
      for (final screen in [PlanScreen, MatchScreen, ResultScreen]) {
        var steps = 0;
        while (find.byType(screen).evaluate().isEmpty) {
          expect(steps++, lessThan(3000), reason: 'stuck before $screen');
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(store.matches, hasLength(1));
      final isWon = store.matches.single.isWon;
      expect(find.text(isWon ? 'YOU WIN' : 'YOU LOSE'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
