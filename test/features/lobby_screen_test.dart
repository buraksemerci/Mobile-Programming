import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/theme.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/features/lobby/lobby_screen.dart';
import 'package:football_blind_draft/services/lobby.dart';
import 'package:football_blind_draft/services/room_link.dart';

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
  final tried = <String>[];

  @override
  Future<OpenRoom> open(Club club) async =>
      isOffline ? throw const LobbyException(JoinError.offline) : room;

  @override
  Future<RoomLink> join(String code, Club club) async {
    tried.add(code);
    throw const LobbyException(JoinError.noRoom);
  }
}

void main() {
  Future<void> open(WidgetTester tester, Lobby lobby) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: LobbyScreen(lobby: lobby, club: botClubs.first, onMatch: (_) {}),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows my code and tries a full code at once', (tester) async {
    final lobby = _Lobby();
    await open(tester, lobby);
    expect(find.text('GOAL'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    expect(lobby.tried, isEmpty);
    await tester.enterText(find.byType(TextField), 'abcd');
    await tester.pump();
    expect(lobby.tried, ['ABCD']);
    expect(find.text(JoinError.noRoom.message), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    expect(lobby.room.isClosed, isTrue);
  });

  testWidgets('can try again without a connection', (tester) async {
    final lobby = _Lobby()..isOffline = true;
    await open(tester, lobby);
    lobby.isOffline = false;
    await tester.tap(find.textContaining('retry'));
    await tester.pump();
    expect(find.text('GOAL'), findsOneWidget);
  });
}
