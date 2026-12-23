import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/app.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/keeper.dart';
import 'package:football_blind_draft/core/models/league.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';
import 'package:football_blind_draft/services/leagues.dart';
import 'package:football_blind_draft/features/home/home_screen.dart';
import 'package:football_blind_draft/features/league/league_model.dart';
import 'package:football_blind_draft/features/match/match_flow.dart';
import 'package:football_blind_draft/features/match/result_screen.dart';
import 'package:football_blind_draft/features/pack/pack_view.dart';
import 'package:football_blind_draft/features/settings/settings_screen.dart';
import 'package:football_blind_draft/features/social/friends_screen.dart';
import 'package:football_blind_draft/features/social/match_caller.dart';
import 'package:football_blind_draft/features/social/social.dart';
import 'package:football_blind_draft/services/game_store.dart';
import 'package:football_blind_draft/services/lobby.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_leagues.dart';
import '../test_app.dart';

/// Another phone, with the matches it was brought to.
class Phone {
  Phone(this.store, this.social) {
    social.caller.onMatch = matches.add;
  }

  final GameStore store;
  final Social social;
  final matches = <ArrangedMatch>[];

  LeagueModel get league => social.league;
  League get table => league.league!;
}

void main() {
  late FakeServer server;
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  Future<GameStore> storeOf(Club club) async {
    SharedPreferences.setMockInitialValues({'tutorialDone': true});
    final store = GameStore(await SharedPreferences.getInstance());
    await store.saveClub(club);
    await store.saveKeeper(const KeeperLook(name: 'Kaleci'));
    if (!store.isTutorialDone) store.finishTutorial();
    return store;
  }

  Future<Phone> phone(String uid, Club club) async {
    final store = await storeOf(club);
    final social = Social(
      store,
      FakeLobby(server, uid),
      FakePhone(server, uid),
      FakeFriends(server, uid),
    );
    addTearDown(social.dispose);
    return Phone(store, social);
  }

  /// [count] phones in one league.
  Future<List<Phone>> phones(int count) async {
    final all = [
      for (var i = 0; i < count; i++) await phone('p$i', botClubs[i]),
    ];
    await all.first.league.found('Sahil Ligi');
    for (final phone in all.skip(1)) {
      await phone.league.join('KLMNP');
    }
    await pumpEventQueue();
    return all;
  }

  setUp(() => server = FakeServer());

  test('friends found a league, join it and talk', () async {
    final [a, b] = await phones(2);
    expect(a.table.name, 'Sahil Ligi');
    expect(a.table.table, hasLength(2));
    expect(await b.league.say('  selam '), isTrue);
    expect(await b.league.say('   '), isFalse);
    await pumpEventQueue();
    expect((a.table.feed.single as LeagueMessage).text, 'selam');
    expect(a.league.hasNews, isTrue);
    expect(b.league.hasNews, isFalse);
    a.league.see();
    expect(a.league.hasNews, isFalse);
  });

  test('a wrong code joins nothing', () async {
    final a = await phone('a', botClubs[0]);
    await expectLater(a.league.join('XXXXX'), throwsA(isA<LobbyException>()));
    expect(a.store.leagueCode, isNull);
    expect(a.league.isMember, isFalse);
  });

  test('whoever comes first plays an open call; it counts once', () async {
    final [a, b, c] = await phones(3);
    a.league.toggleCall();
    await pumpEventQueue();
    expect(a.social.caller.calling, LeagueModel.everybody);
    final call = b.table.calls.single;
    expect(b.league.hasNews, isTrue);
    expect(await b.league.answer(call), isTrue);
    expect(await c.league.answer(call), isFalse);
    await pumpEventQueue();
    expect(a.social.caller.calling, isNull);
    expect(b.table.calls, isEmpty);
    expect(
      (a.matches.single.isMyCall, b.matches.single.isMyCall),
      (true, false),
    );
    expect(c.matches, isEmpty);

    a.matches.single.onResult!(MatchResult.walkover(Side.away));
    b.matches.single.onResult!(MatchResult.walkover(Side.away));
    await pumpEventQueue();
    for (final phone in [a, b, c]) {
      final leader = phone.table.table.first;
      expect((leader.uid, leader.played, leader.points), ('p1', 1, 3));
      expect(leader.difference, 3);
      expect(phone.table.feed.single, isA<LeagueResult>());
    }
  });

  test('a call taken back is gone, and a match of mine ends it', () async {
    final [a, b] = await phones(2);
    a.league.toggleCall();
    await pumpEventQueue();
    a.league.toggleCall();
    await pumpEventQueue();
    expect(b.table.calls, isEmpty);
    expect(server.rooms.values.single.isClosed, isTrue);

    a.league.toggleCall();
    await pumpEventQueue();
    a.social.caller.enter();
    await pumpEventQueue();
    expect(b.table.calls, isEmpty);
    a.league.toggleCall();
    await pumpEventQueue();
    expect(b.table.calls, isEmpty);
  });

  test('a cup goes from the draw to the champion', () async {
    final all = await phones(3);
    await all[0].league.foundCup();
    await all[1].league.joinCup();
    await all[2].league.joinCup();
    await pumpEventQueue();
    // The others hear of it; who plays in it asks for no other match.
    expect(all[1].league.hasNews, isTrue);
    expect((all[1].table.feed.single as CupNews).cup.isStarted, isFalse);
    all[0].league.toggleCall();
    await pumpEventQueue();
    expect(all[0].social.caller.calling, isNull);
    all[1].league.see();
    await all[0].league.startCup();
    await pumpEventQueue();
    expect(all[1].league.hasNews, isTrue);
    expect((all[1].table.feed.single as CupNews).cup.isStarted, isTrue);
    expect(all.where((phone) => phone.league.tie != null), hasLength(2));
    for (var i = 0; i < 2; i++) {
      final cup = all[0].table.cup!;
      final open = cup.rounds.expand((r) => r).firstWhere((t) => t.isOpen);
      Phone of(String uid) => all[int.parse(uid.substring(1))];
      final home = of(open.home!), away = of(open.away!);
      home.league.playTie(open);
      await pumpEventQueue();
      expect(home.social.caller.calling, open.away);
      away.league.playTie(open);
      await pumpEventQueue();
      expect(home.matches.last.link.info.isFinal, isTrue);
      home.matches.last.onResult!(MatchResult.walkover(Side.home));
      away.matches.last.onResult!(MatchResult.walkover(Side.home));
      await pumpEventQueue();
    }
    final cup = all[2].table.cup!;
    expect(cup.winner, isNotNull);
    expect(cup.isDone, isTrue);
    expect(all[0].table.table.first.played, 0);
    expect(all.any((phone) => phone.league.isInCup), isFalse);
    expect(await all[1].league.foundCup(), isTrue);
    await pumpEventQueue();
    // The next cup does not push the last one out of the chat.
    final news = all[2].table.feed.whereType<CupNews>().toList();
    expect([for (final n in news) n.cup.winner], [cup.winner, null]);
    expect(all[2].table.feed.whereType<LeagueMessage>(), isEmpty);
  });

  test('a match between friends of the league is in its chat too', () async {
    final [a, b] = await phones(2);
    final room = await FakeLobby(
      server,
      'p0',
    ).open(botClubs[0], isFinal: false);
    final link = await FakeLobby(server, 'p1').join(room.code, botClubs[1]);
    b.league.reportFriendly(link.info, MatchResult.walkover(Side.home));
    await pumpEventQueue();
    final result = a.table.feed.single as LeagueResult;
    expect((result.homeGoals, result.awayGoals), (3, 0));
    // The server has no plans of a walkover: the score alone.
    final (again, cards) = await a.league.replay(result);
    expect(again.goals(Side.home), 3);
    expect(cards, isEmpty);

    final pool = generatePool(players, 7);
    final plans = {
      Side.home: bestPlan([for (var i = 0; i < pool.length; i += 2) pool[i]]),
      Side.away: bestPlan([for (var i = 1; i < pool.length; i += 2) pool[i]]),
    };
    final played = PlayedMatch(
      seed: 7,
      isFinal: false,
      before: plans,
      after: plans,
    );
    final whole = played.play();
    final other = LeagueResult(
      match: 'again',
      room: 'ROOM',
      home: 'p0',
      away: 'p1',
      homeGoals: whole.goals(Side.home),
      awayGoals: whole.goals(Side.away),
    );
    server.played['again'] = played;
    final (seen, lineups) = await a.league.replay(other);
    expect(seen.stats, whole.stats);
    expect(seen.star?.id, whole.star?.id);
    expect(lineups, isNotEmpty);
  });

  test('friends invite each other; no is an answer too', () async {
    final a = await phone('a', botClubs[0]), b = await phone('b', botClubs[1]);
    await pumpEventQueue();
    await expectLater(
      a.social.friends.add('zzz'),
      throwsA(isA<LobbyException>()),
    );
    await a.social.friends.add('b');
    await pumpEventQueue();
    expect(b.social.friends.friends.single.club.code, botClubs[0].code);

    a.social.friends.toggleInvite(a.social.friends.friends.single);
    await pumpEventQueue();
    b.social.friends.decline(b.social.friends.invite!.$2);
    await pumpEventQueue();
    expect(b.social.friends.invite, isNull);
    expect(a.social.caller.calling, isNull);

    a.social.friends.toggleInvite(a.social.friends.friends.single);
    await pumpEventQueue();
    b.social.friends.accept(b.social.friends.invite!.$2);
    await pumpEventQueue();
    expect((a.matches.length, b.matches.length), (1, 1));
    expect(b.social.friends.invite, isNull);

    a.social.friends.toggleInvite(a.social.friends.friends.single);
    await pumpEventQueue();
    server.now += 60001;
    expect(b.social.friends.invite, isNull);
  });

  test('who leaves is out of the table and out of the league', () async {
    final [a, b] = await phones(2);
    await b.league.leave();
    await pumpEventQueue();
    expect(b.league.isMember, isFalse);
    expect(b.league.league, isNull);
    expect(a.table.table.single.uid, 'p0');
  });

  for (final size in const [Size(402, 874), Size(360, 640)]) {
    testWidgets('calls and invitations open the match from any screen on '
        '${size.width.round()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> settle([int steps = 16]) async {
        for (var i = 0; i < steps; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      final b = await phone('b', botClubs[1]);
      final store = await storeOf(botClubs[0]);
      store.saveLanguage('en');
      await tester.pumpWidget(
        FootballBlindDraftApp(
          players: players,
          store: store,
          lobby: FakeLobby(server, 'a'),
          leagues: FakePhone(server, 'a'),
          friends: FakeFriends(server, 'a'),
        ),
      );
      // An invitation waits until the intro is over.
      await settle(2);
      await b.social.friends.add('a');
      await settle(2);
      b.social.friends.toggleInvite(b.social.friends.friends.single);
      await settle(3);
      expect(find.byType(NoticeBar), findsNothing);
      for (var i = 0; i < 100; i++) {
        if (find.byType(HomeScreen).evaluate().isNotEmpty) break;
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle();
      final context = tester.element(find.byType(HomeScreen));
      expect(find.byType(NoticeBar), findsOneWidget);
      b.social.caller.cancel();
      await b.social.friends.remove('a');
      await settle();
      expect(find.byType(NoticeBar), findsNothing);
      await tester.tap(find.text('LEAGUE'));
      await settle();
      await tester.tap(find.text('FOUND A LEAGUE'));
      await settle();
      await tester.enterText(find.byType(TextField), 'Sahil Ligi');
      // The parts of the league are there once the keyboard has gone.
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pump();
      await tester.tap(find.text('FOUND A LEAGUE'));
      await settle();
      expect(find.text('CHAT'), findsNothing);
      tester.view.viewInsets = FakeViewPadding.zero;
      await settle();
      expect(find.text('CHAT'), findsOneWidget);
      await b.league.join('KLMNP');
      await settle();
      expect(find.text('MAVİ MARTI SK'), findsOneWidget);

      // My call stands in the chat while I go on in the menus.
      await tester.tap(find.text('CHAT'));
      await settle();
      await tester.tap(find.text('ASK FOR A MATCH'));
      await settle();
      expect(find.text('LOOKS FOR A MATCH'), findsOneWidget);
      await tester.tap(find.text('PLAY').last);
      await settle();
      await b.league.say('geldim');
      await settle();
      expect(find.byType(NewBadge), findsWidgets);
      await tester.tap(find.byTooltip('SETTINGS'));
      await settle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await b.league.answer(b.table.calls.single);
      await settle(9);
      expect(find.text('YOUR MATCH IS ON'), findsOneWidget);
      await settle();
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byType(MatchFlow), findsOneWidget);
      await settle(20);
      expect(find.text('YOUR MATCH IS ON'), findsNothing);
      Navigator.of(context).popUntil((route) => route.isFirst);
      await settle();
      expect(find.byType(MatchFlow), findsNothing);

      // Two others have played: whoever is in the league can look back at it.
      await FakePhone(server, 'b').report(
        'KLMNP',
        LeagueResult(
          match: 'm',
          room: 'ROOM',
          home: 'b',
          away: 'a',
          homeGoals: 4,
          awayGoals: 1,
          at: ++server.now,
        ),
      );
      await tester.tap(find.text('LEAGUE'));
      await settle();
      await tester.tap(find.text('CHAT'));
      await settle();
      // A touch beside the field puts the keyboard away.
      await tester.showKeyboard(find.byType(TextField));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.tapAt(
        tester.getTopLeft(find.byType(ListView)) + const Offset(4, 4),
      );
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(find.text('4 – 1'));
      await settle(50);
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.text('YOU LOSE'), findsOneWidget);
      await tester.tap(find.text('CLOSE'));
      await settle();
      expect(find.byType(ResultScreen), findsNothing);
      await tester.tap(find.text('PLAY').last);
      await settle();

      // A friend's invitation comes in over the friends.
      await tester.tap(find.bySemanticsLabel('Friends'));
      await settle();
      expect(find.byType(FriendsScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ZZZZZZ');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Add a friend'));
      await settle();
      expect(find.text('Nobody has this code'), findsOneWidget);
      await b.social.friends.add('a');
      await settle();
      b.social.friends.toggleInvite(b.social.friends.friends.single);
      await settle();
      expect(find.byType(NoticeBar), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Accept'));
      await settle(30);
      expect(find.byType(MatchFlow), findsOneWidget);
      expect(find.byType(NoticeBar), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }

  testWidgets('the menu stays away while a rematch is on', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final store = await storeOf(botClubs[0]);
    final navigator = GlobalKey<NavigatorState>();
    Route<void> route(String name) => PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => Text(name, textDirection: TextDirection.ltr),
    );
    await tester.pumpWidget(
      testApp(
        navigatorKey: navigator,
        HomeScreen(
          store: store,
          onPlay: () async {},
          onPractice: () => navigator.currentState!.push(route('first')),
          onFriend: () async {},
          onSettings: () async {},
        ),
      ),
    );
    await settle();
    final button = find.text('PRACTICE VS BOT');
    final place = tester.getCenter(button);
    await tester.tap(button);
    await settle();
    navigator.currentState!.pushReplacement(route('second'));
    await settle();
    expect(find.text('second'), findsOneWidget);
    expect(tester.getCenter(button), isNot(place));
    navigator.currentState!.pop();
    await settle();
    expect(tester.getCenter(button), place);
  });
}
