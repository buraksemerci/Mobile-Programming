import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/draft/auction_state.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/models/team_plan.dart';
import 'package:football_blind_draft/core/online/bid_log.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/core/sim/penalty_duel.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';
import 'package:football_blind_draft/services/leagues.dart';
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
  final plans = {for (final half in MatchHalf.values) half: <Side, TeamPlan>{}};
  final bothPlans = {
    for (final half in MatchHalf.values) half: Completer<Map<Side, TeamPlan>>(),
  };
  final firstPlanAt = Completer<int>();
  final zones = <(int, Side), Completer<PenaltyZone>>{};

  Completer<PenaltyZone> zone(int kick, Side side) =>
      zones.putIfAbsent((kick, side), Completer.new);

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
  _Link(this._server, Side side, {int seed = 7, bool isFinal = true})
    : info = RoomInfo(
        code: 'TEST',
        mySide: side,
        clubs: {Side.home: botClubs.first, Side.away: botClubs.last},
        seed: seed,
        startsAt: _server.now(),
        isFinal: isFinal,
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
  Future<void> sendPlan(MatchHalf half, TeamPlan plan) async {
    final plans = _server.plans[half]!..[info.mySide] = plan;
    if (!_server.firstPlanAt.isCompleted) _server.firstPlanAt.complete(now());
    if (plans.length == 2) _server.bothPlans[half]!.complete(plans);
  }

  @override
  Future<int> get firstPlanAt => _server.firstPlanAt.future;

  @override
  Future<Map<Side, TeamPlan>> plans(MatchHalf half) =>
      _server.bothPlans[half]!.future;

  @override
  Future<Side> get walkover => Completer<Side>().future;

  @override
  Future<void> sendZone(int kick, PenaltyZone zone) async {
    await Future<void>.delayed(_server.delay);
    _server.zone(kick, info.mySide).complete(zone);
  }

  @override
  Future<PenaltyZone> rivalZone(int kick) =>
      _server.zone(kick, info.mySide.other).future;

  bool isSettled = false;

  @override
  void settle() => isSettled = true;

  @override
  void close() => _bids.close();
}

String _fingerprint(MatchResult r) => jsonEncode([
  for (final e in r.events) e.toJson(),
  for (final k in r.penalties) k.toJson(),
  r.stats,
]);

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

    for (var step = 0; step < 4000; step++) {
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

    // This is a final: nine players each.
    expect(home.state.value.squad(Side.home), hasLength(9));

    final firstHalves = await Future.wait([
      for (final room in rooms)
        room.submitPlan(bestPlan(room.state.value.squad(room.mySide))),
    ]);
    expect(_fingerprint(firstHalves.first), _fingerprint(firstHalves.last));
    expect(firstHalves.first.isHalfTime, isTrue);
    final results = await Future.wait([
      for (final room in rooms)
        room.submitHalfTimePlan(
          bestPlan(
            room.state.value.squad(room.mySide).reversed.take(6).toList(),
            isAllOut: room == home,
          ),
        ),
    ]);
    expect(_fingerprint(results.first), _fingerprint(results.last));
    expect(results.first.winner == null, home.duel != null);
    for (final room in rooms) {
      room.dispose();
    }
  });

  testWidgets('a level match is settled by the kicks of both players', (
    tester,
  ) async {
    final pool = generatePool(players, 3);
    final plans = {
      Side.home: bestPlan([for (var i = 0; i < pool.length; i += 2) pool[i]]),
      Side.away: bestPlan([for (var i = 1; i < pool.length; i += 2) pool[i]]),
    };
    // The first seed that ends level.
    var seed = 1;
    while (PlayedMatch(
          seed: seed,
          isFinal: false,
          before: plans,
          after: plans,
        ).play().winner !=
        null) {
      seed++;
    }
    final server = _Server(
      () => tester.binding.clock.now().millisecondsSinceEpoch,
      delay: const Duration(milliseconds: 120),
    );
    final links = [
      for (final side in Side.values)
        _Link(server, side, seed: seed, isFinal: false),
    ];
    final rooms = [
      for (final link in links) OnlineMatchRoom(link, players: players),
    ];
    await Future.wait([
      for (final room in rooms) room.submitPlan(plans[room.mySide]!),
    ]);
    final results = await Future.wait([
      for (final room in rooms) room.submitHalfTimePlan(plans[room.mySide]!),
    ]);
    expect(links.any((link) => link.isSettled), isFalse);

    final random = Random(5);
    final zones = <Map<Side, PenaltyZone>>[];
    while (!rooms.first.duel!.isOver) {
      final chosen = {
        for (final side in Side.values)
          side: PenaltyZone.values[random.nextInt(6)],
      };
      zones.add(chosen);
      Future<void> kick(OnlineMatchRoom room) async {
        final duel = room.duel!, mine = chosen[room.mySide]!;
        final isMine = duel.side == room.mySide;
        final rival = await room.rivalZone(mine);
        duel.play(shot: isMine ? mine : rival, dive: isMine ? rival : mine);
      }

      for (final room in rooms) {
        unawaited(kick(room));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 1));
    expect(links.every((link) => link.isSettled), isTrue);
    final ends = [
      for (final (i, room) in rooms.indexed)
        _fingerprint(results[i].withPenalties(room.duel!.kicks)),
    ];
    expect(ends.first, ends.last);
    // Looked back at later, it is the same match with the same kicks.
    final again = PlayedMatch(
      seed: seed,
      isFinal: false,
      before: plans,
      after: plans,
      zones: zones,
    ).play();
    expect(_fingerprint(again), ends.first);
    expect(again.winner, rooms.first.duel!.winner);
    for (final room in rooms) {
      room.dispose();
    }
  });

  testWidgets('a bid at the last moment is not lost on a slow line', (
    tester,
  ) async {
    final server = _Server(
      () => tester.binding.clock.now().millisecondsSinceEpoch,
      delay: const Duration(milliseconds: 400),
    );
    final rooms = [
      for (final side in Side.values)
        OnlineMatchRoom(_Link(server, side), players: players),
    ];
    final opener = rooms.first.state.value.opener;
    final me = rooms[opener.index];
    final rival = rooms[opener.other.index];
    unawaited(me.placeBid(1));
    while (rival.state.value.bid == 0) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    // 50 ms before the clock shows zero; it reaches the server 350 ms late.
    final deadline = rival.state.value.deadline;
    while (rival.now() < deadline - 50) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    unawaited(rival.placeBid(2));
    await tester.pump(const Duration(milliseconds: 900));
    for (final room in rooms) {
      expect(room.state.value.phase, AuctionPhase.bidding);
      expect(room.state.value.leader, rival.mySide);
      expect(room.state.value.bid, 2);
    }
    // After zero nobody can start a new bid.
    while (me.now() < me.state.value.deadline) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    unawaited(me.placeBid(3));
    await tester.pump(const Duration(milliseconds: 900));
    expect(me.state.value.bid, 2);
    for (final room in rooms) {
      room.dispose();
    }
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a higher bid survives when the rival was faster', (
    tester,
  ) async {
    final server = _Server(
      () => tester.binding.clock.now().millisecondsSinceEpoch,
      delay: const Duration(milliseconds: 120),
    );
    final rooms = [
      for (final side in Side.values)
        OnlineMatchRoom(_Link(server, side), players: players),
    ];
    final first = rooms[rooms.first.state.value.opener.index];
    final second = rooms[first.mySide.other.index];
    await tester.pump(const Duration(milliseconds: 3200));
    unawaited(first.placeBid(1));
    await tester.pump(const Duration(milliseconds: 10));
    unawaited(second.placeBid(5));
    await tester.pump(const Duration(seconds: 1));
    for (final room in rooms) {
      expect(
        (room.state.value.leader, room.state.value.bid),
        (second.mySide, 5),
      );
      room.dispose();
    }
    await tester.pump(const Duration(seconds: 1));
  });
}
