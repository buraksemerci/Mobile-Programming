import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/auction_state.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/models/team_plan.dart';
import 'package:football_blind_draft/core/online/bid_log.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';
import 'package:football_blind_draft/services/online_match_room.dart';
import 'package:football_blind_draft/services/room_link.dart';

/// A server in memory. Like the real one it stamps the time and keeps only the
/// first of two bids for the same place; news takes [delay] to arrive.
class _Server {
  _Server(this.now, {required this.delay});

  final int Function() now;
  final Duration delay;
  final bids = <LoggedBid>[];
  final listeners = <StreamController<List<LoggedBid>>>[];
  final plans = <Side, TeamPlan>{};
  final bothPlans = Completer<Map<Side, TeamPlan>>();

  void publish() {
    final all = [...bids];
    for (final listener in listeners) {
      Timer(delay, () {
        if (!listener.isClosed) listener.add(all);
      });
    }
  }
}

class _Link implements RoomLink {
  _Link(this._server, Side side)
    : info = RoomInfo(
        code: 'TEST',
        mySide: side,
        clubs: {Side.home: botClubs.first, Side.away: botClubs.last},
        seed: 7,
        startsAt: _server.now(),
      ) {
    _server.listeners.add(_bids);
  }

  final _Server _server;
  final _bids = StreamController<List<LoggedBid>>();

  @override
  final RoomInfo info;

  @override
  int now() => _server.now();

  @override
  Stream<List<LoggedBid>> get bids => _bids.stream;

  @override
  Future<bool> sendBid({
    required int card,
    required int index,
    required int amount,
  }) async {
    await Future<void>.delayed(_server.delay);
    if (_server.bids.any((b) => b.card == card && b.index == index)) {
      return false;
    }
    _server
      ..bids.add(
        LoggedBid(
          card: card,
          index: index,
          side: info.mySide,
          amount: amount,
          at: now(),
        ),
      )
      ..publish();
    return true;
  }

  @override
  Future<void> sendPlan(TeamPlan plan) async {
    _server.plans[info.mySide] = plan;
    if (_server.plans.length == 2) _server.bothPlans.complete(_server.plans);
  }

  @override
  Future<Map<Side, TeamPlan>> get plans => _server.bothPlans.future;

  @override
  Future<Side> get walkover => Completer<Side>().future;

  @override
  void close() => _bids.close();
}

void main() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );

  testWidgets('two phones see the same draft and the same match', (
    tester,
  ) async {
    final server = _Server(
      () => tester.binding.clock.now().millisecondsSinceEpoch,
      delay: const Duration(milliseconds: 120),
    );
    final home = OnlineMatchRoom(_Link(server, Side.home), players: players);
    final away = OnlineMatchRoom(_Link(server, Side.away), players: players);
    final rooms = [home, away];

    for (var step = 0; step < 3000; step++) {
      if (rooms.every(
        (room) => room.state.value.phase == AuctionPhase.finished,
      )) {
        break;
      }
      // Both bid at the very same moment, up to 4 coins for a card.
      if (step % 9 == 0) {
        for (final room in rooms) {
          if (room.state.value.bid < 4) {
            unawaited(room.placeBid(room.state.value.bid + 1));
          }
        }
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(home.state.value.phase, AuctionPhase.finished);
    expect(jsonEncode(home.state.value), jsonEncode(away.state.value));
    expect(server.bids.length, greaterThan(12));

    final results = await Future.wait([
      for (final room in rooms)
        room.submitPlan(bestPlan(room.state.value.squad(room.mySide))),
    ]);
    expect(jsonEncode(results.first), jsonEncode(results.last));
    for (final room in rooms) {
      room.dispose();
    }
  });
}
