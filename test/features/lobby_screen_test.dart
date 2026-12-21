import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/features/lobby/lobby_screen.dart';
import 'package:football_blind_draft/services/lobby.dart';
import 'package:football_blind_draft/services/room_link.dart';

import '../test_app.dart';

class _Room implements OpenRoom {
  bool isClosed = false;

  @override
  String get code => 'GOAL';

  @override
  Future<RoomLink> get joined => Completer<RoomLink>().future;

  @override
  Future<void> close() async => isClosed = true;
}

class _Lobby implements Lobby {
  final room = _Room();
  bool isOffline = false;
  bool? openedFinal;
  final tried = <String>[];

  @override
  Future<OpenRoom> open(Club club, {required bool isFinal}) async {
    openedFinal = isFinal;
    return isOffline ? throw const LobbyException(JoinError.offline) : room;
  }

  @override
  Future<RoomLink> join(String code, Club club) async {
    tried.add(code);
    throw const LobbyException(JoinError.noRoom);
  }
}

void main() {
  /// Lets the parts of the screen, or of a new step, come in.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, Lobby lobby) async {
    await tester.pumpWidget(
      testApp(LobbyScreen(lobby: lobby, club: botClubs.first, onMatch: (_) {})),
    );
    await tester.pump();
    // The parts come in from the edges.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a code appears only after a game is created', (tester) async {
    final lobby = _Lobby();
    await open(tester, lobby);
    expect(find.text('GOAL'), findsNothing);
    expect(lobby.openedFinal, isNull);

    await tester.tap(find.text('FINAL'));
    await tester.pump();
    await tester.tap(find.text('CREATE'));
    await settle(tester);
    expect(find.text('GOAL'), findsOneWidget);
    expect(lobby.openedFinal, isTrue);

    // Back to the choice closes the room.
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(lobby.room.isClosed, isTrue);
    expect(find.text('JOIN'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a full code is tried at once', (tester) async {
    final lobby = _Lobby();
    await open(tester, lobby);
    await tester.tap(find.text('JOIN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    expect(lobby.tried, isEmpty);
    await tester.enterText(find.byType(TextField), 'abcd');
    await tester.pump();
    expect(lobby.tried, ['ABCD']);
    expect(find.text('No game with this code'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('can try again without a connection', (tester) async {
    final lobby = _Lobby()..isOffline = true;
    await open(tester, lobby);
    await tester.tap(find.text('CREATE'));
    await settle(tester);
    lobby.isOffline = false;
    await tester.tap(find.text('TRY AGAIN'));
    await settle(tester);
    expect(find.text('GOAL'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
