import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/features/plan/plan_controls.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/match_record.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/features/match/match_flow.dart';
import 'package:football_blind_draft/features/match/match_screen.dart';
import 'package:football_blind_draft/features/match/penalty_screen.dart';
import 'package:football_blind_draft/features/match/result_screen.dart';
import 'package:football_blind_draft/features/plan/plan_screen.dart';
import 'package:football_blind_draft/services/bot_match_room.dart';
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

  for (final (name, size, seed, isLevel) in [
    ('iPhone 17', const Size(402, 874), 5, false),
    ('small phone', const Size(360, 640), 5, false),
    // Level after 90 minutes: the penalties are played on the way.
    ('iPhone 17, with penalties', const Size(402, 874), 3, true),
  ]) {
    testWidgets('a match against the bot runs to the result on a $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final store = GameStore(await SharedPreferences.getInstance());
      await store.saveClub(club);
      await tester.pumpWidget(
        testApp(
          MatchFlow(
            store: store,
            rival: botClubs.first,
            onAgain: () {},
            createRoom: () => BotMatchRoom(
              players: players,
              clubs: {Side.home: club, Side.away: botClubs.first},
              random: Random(seed),
              clock: () => tester.binding.clock.now().millisecondsSinceEpoch,
            ),
          ),
        ),
      );

      var plans = 0;
      // Only the line-up waits for the player, twice; the rest ends on its own.
      for (final screen in [
        PlanScreen,
        MatchScreen,
        PlanScreen,
        MatchScreen,
        if (isLevel) PenaltyScreen,
        ResultScreen,
      ]) {
        var steps = 0;
        while (find.byType(screen).evaluate().isEmpty) {
          expect(steps++, lessThan(3000), reason: 'stuck before $screen');
          await tester.pump(const Duration(milliseconds: 100));
        }
        if (screen == PlanScreen) {
          // The coach's screen comes in first.
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          await tester.pump(const Duration(minutes: 3));
          expect(find.byType(PlanScreen), findsOneWidget);
          final isHalfTime = find.byType(AllOutSwitch).evaluate().isNotEmpty;
          expect(isHalfTime, plans++ == 1);
          if (isHalfTime) await tester.tap(find.byType(AllOutSwitch));
          await tester.tap(find.byType(ReadyButton));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(store.matches, hasLength(1));
      expect(store.matches.single.hasPenalties, isLevel);
      if (isLevel) expect(store.matches.single.outcome, isNot(Outcome.draw));
      final title = switch (store.matches.single.outcome) {
        Outcome.win => 'YOU WIN',
        Outcome.draw => 'DRAW',
        Outcome.loss => 'YOU LOSE',
      };
      expect(find.text(title), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
