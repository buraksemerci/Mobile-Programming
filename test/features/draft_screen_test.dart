import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/theme.dart';
import 'package:football_blind_draft/app/widgets/club_crest.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/features/draft/draft_screen.dart';
import 'package:football_blind_draft/services/bot_match_room.dart';

final _kbs = Club(
  name: 'Kuzey Boğaz SK',
  code: 'KBS',
  crest: starterCrests.first,
);
final _yld = botClubs.first;

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  late BotMatchRoom room;
  var isFinished = false;
  setUp(() => isFinished = false);

  Future<void> openDraft(WidgetTester tester, Size size, int seed) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: DraftScreen(
          onFinished: () => isFinished = true,
          room: room = BotMatchRoom(
            players: players,
            clubs: {Side.home: _kbs, Side.away: _yld},
            random: Random(seed),
            clock: () => tester.binding.clock.now().millisecondsSinceEpoch,
          ),
        ),
      ),
    );
  }

  Finder bidButton() => find.text('+1');

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('a whole draft against the bot on a $name', (tester) async {
      await openDraft(tester, size, 3);
      expect(find.text('1 / 12'), findsOneWidget);
      final counter = tester.getRect(find.text('1 / 12'));
      for (final crest in find.byType(ClubCrest).evaluate()) {
        final rect = tester.getRect(find.byWidget(crest.widget));
        expect(rect.overlaps(counter), isFalse);
      }
      for (var i = 0; i < 4000; i++) {
        if (isFinished) break;
        // Taps on a disabled button simply do nothing.
        if (i % 14 == 0) {
          if (bidButton().evaluate().isNotEmpty) {
            await tester.tap(bidButton(), warnIfMissed: false);
          }
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(isFinished, isTrue);
      expect(room.state.value.squad(Side.home), hasLength(6));
      await tester.pumpWidget(const SizedBox());
      room.dispose();
    });
  }

  testWidgets('custom bid is chosen in the button row', (tester) async {
    await openDraft(tester, const Size(402, 874), 3);
    final bid = find.textContaining(RegExp(r'^Bid \d+$'));
    for (var i = 0; i < 100 && bid.evaluate().isEmpty; i++) {
      await tester.tap(find.text('…'), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    final before = int.parse(tester.widget<Text>(bid).data!.substring(4));
    await tester.tap(find.text('+'));
    await tester.pump();
    expect(find.text('Bid ${before + 1}'), findsOneWidget);
    await tester.tap(bid);
    await tester.pump();
    expect(bid, findsNothing);
    expect(find.bySemanticsLabel(RegExp('KBS leads')), findsOneWidget);
    expect(find.text('${before + 1}'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    room.dispose();
  });

  for (final canLeave in [true, false]) {
    testWidgets('the draft can be left: $canLeave', (tester) async {
      final room = _Room(
        players: players,
        clubs: {Side.home: _kbs, Side.away: _yld},
        random: Random(3),
        clock: () => tester.binding.clock.now().millisecondsSinceEpoch,
        canLeave: canLeave,
      );
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          navigatorKey: navigator,
          home: const SizedBox(),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => DraftScreen(room: room, onFinished: () {}),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final close = find.byTooltip('Leave');
      expect(close, canLeave ? findsOneWidget : findsNothing);
      // The system back button follows the same rule.
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byType(DraftScreen),
        canLeave ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      room.dispose();
    });
  }
}

/// A room that can behave like one with a person on the other side.
class _Room extends BotMatchRoom {
  _Room({
    required super.players,
    required super.clubs,
    super.random,
    super.clock,
    required this.canLeave,
  });

  @override
  final bool canLeave;
}
