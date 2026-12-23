import 'dart:async';

import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/friend.dart';
import 'package:football_blind_draft/core/models/league.dart';
import 'package:football_blind_draft/core/models/league_cup.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/online/bid_log.dart';
import 'package:football_blind_draft/core/models/team_plan.dart';
import 'package:football_blind_draft/core/sim/penalty_duel.dart';
import 'package:football_blind_draft/services/friends.dart';
import 'package:football_blind_draft/services/leagues.dart';
import 'package:football_blind_draft/services/lobby.dart';
import 'package:football_blind_draft/services/room_link.dart';

/// One server for the phones of a test.
class FakeServer {
  final leagues = <String, FakeLeague>{};
  final rooms = <String, FakeRoom>{};
  int now = 1000000;

  final played = <String, PlayedMatch>{};
  final clubs = <String, Club>{};
  final friends = <String, Set<String>>{};
  final invites = <String, Map<String, FriendInvite>>{};
  final changes = StreamController<void>.broadcast();
}

class FakeLeague {
  FakeLeague(this.name);

  final String name;
  final clubs = <String, Club>{};
  final results = <String, LeagueResult>{};
  final messages = <LeagueMessage>[];
  final calls = <String, LeagueCall>{};
  String? cup, cupOwner;
  int cupAt = 0;
  final players = <String>[];
  var order = <String>[];
  bool isCupDone = false;
  final changes = StreamController<void>.broadcast(sync: true);
}

class FakeRoom implements OpenRoom {
  FakeRoom(this.code, this.host, this.hostId, {required this.isFinal});

  @override
  final String code;
  final Club host;
  final String hostId;
  final bool isFinal;
  final _joined = Completer<RoomLink>();
  bool isClosed = false;

  @override
  Future<RoomLink> get joined => _joined.future;

  @override
  Future<void> close() async => isClosed = true;
}

class FakeLink implements RoomLink {
  FakeLink(this.info);

  @override
  final RoomInfo info;
  bool isClosed = false;

  @override
  int now() => 0;
  @override
  Stream<List<LoggedBid>> get bids => const Stream.empty();
  @override
  Future<bool> sendBid({
    required int card,
    required int index,
    required int amount,
  }) async => true;
  @override
  Future<void> sendPlan(MatchHalf half, TeamPlan plan) async {}
  @override
  Future<int> get firstPlanAt => Completer<int>().future;
  @override
  Future<Map<Side, TeamPlan>> plans(MatchHalf half) =>
      Completer<Map<Side, TeamPlan>>().future;
  @override
  Future<Side> get walkover => Completer<Side>().future;
  @override
  Future<void> sendZone(int kick, PenaltyZone zone) async {}
  @override
  Future<PenaltyZone> rivalZone(int kick) => Completer<PenaltyZone>().future;
  @override
  void settle() {}
  @override
  void close() => isClosed = true;
}

/// One phone's way to [server].
class FakePhone implements Leagues {
  FakePhone(this.server, this.uid);

  final FakeServer server;
  final String uid;

  FakeLeague _league(String code) =>
      server.leagues[code] ?? (throw const LobbyException(JoinError.noRoom));

  void _change(String code, void Function(FakeLeague league) change) {
    final league = _league(code);
    change(league);
    league.changes.add(null);
  }

  @override
  Future<String> found(String name, Club club) async {
    server.leagues['KLMNP'] = FakeLeague(name)..clubs[uid] = club;
    return 'KLMNP';
  }

  @override
  Future<void> join(String code, Club club) async =>
      _change(code, (league) => league.clubs[uid] = club);

  @override
  Future<void> leave(String code) async =>
      _change(code, (league) => league.clubs.remove(uid));

  @override
  Stream<League?> watch(String code) {
    League? seen() {
      final league = _league(code);
      if (!league.clubs.containsKey(uid)) return null;
      return League(
        code: code,
        name: league.name,
        me: uid,
        clubs: league.clubs,
        results: league.results.values.toList(),
        messages: league.messages,
        calls: league.calls.values.toList(),
        cup: switch (league.cup) {
          null => null,
          final id => LeagueCup(
            id: id,
            owner: league.cupOwner!,
            players: [...league.players],
            order: league.order,
            isDone: league.isCupDone,
            at: league.cupAt,
            results: league.results.values.toList(),
          ),
        },
      );
    }

    late final StreamController<League?> out;
    StreamSubscription<void>? changes;
    out = StreamController(
      onListen: () {
        out.add(seen());
        changes = _league(code).changes.stream.listen((_) => out.add(seen()));
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<void> say(String code, String text) async => _change(
    code,
    (league) => league.messages.add(
      LeagueMessage(
        id: '${league.messages.length}',
        uid: uid,
        text: text,
        at: ++server.now,
      ),
    ),
  );

  @override
  Future<void> call(String code, {required String room, String? to}) async =>
      _change(
        code,
        (league) => league.calls[uid] = LeagueCall(
          from: uid,
          room: room,
          to: to,
          at: ++server.now,
        ),
      );

  @override
  Future<void> hangUp(String code) async =>
      _change(code, (league) => league.calls.remove(uid));

  @override
  Future<PlayedMatch?> played(LeagueResult result) async =>
      server.played[result.match];

  @override
  Future<void> foundCup(String code) async => _change(code, (league) {
    if (league.cup != null && !league.isCupDone) {
      throw const LobbyException(JoinError.full);
    }
    league
      ..cup = 'cup${++server.now}'
      ..cupOwner = uid
      ..cupAt = server.now
      ..isCupDone = false
      ..order = []
      ..players.clear()
      ..players.add(uid);
  });

  @override
  Future<void> joinCup(String code) async =>
      _change(code, (league) => league.players.add(uid));

  @override
  Future<void> startCup(String code, List<String> order) async =>
      _change(code, (league) => league.order = order);

  @override
  Future<void> endCup(String code) async =>
      _change(code, (league) => league.isCupDone = true);

  @override
  Future<void> report(String code, LeagueResult result) async {
    if (_league(code).results.containsKey(result.match)) {
      throw const LobbyException(JoinError.full);
    }
    _change(code, (league) => league.results[result.match] = result);
  }
}

/// One phone's friends on [server]; a player's code is his id.
class FakeFriends implements Friends {
  FakeFriends(this.server, this.uid);

  final FakeServer server;
  final String uid;

  void _change(void Function() change) {
    change();
    server.changes.add(null);
  }

  void _befriend(String other, {required bool isFriend}) => _change(() {
    for (final (a, b) in [(uid, other), (other, uid)]) {
      final friends = server.friends[a] ??= {};
      isFriend ? friends.add(b) : friends.remove(b);
    }
  });

  @override
  Stream<FriendsState> watch(Club club) {
    FriendsState seen() => FriendsState(
      code: uid,
      friends: [
        for (final other in server.friends[uid] ?? <String>{})
          Friend(other, server.clubs[other]!, isOnline: true),
      ],
      invites: [...?server.invites[uid]?.values],
    );

    late final StreamController<FriendsState> out;
    StreamSubscription<void>? changes;
    out = StreamController(
      onListen: () {
        _change(() => server.clubs[uid] = club);
        out.add(seen());
        changes = server.changes.stream.listen((_) => out.add(seen()));
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<void> add(String code) async {
    if (!server.clubs.containsKey(code)) {
      throw const LobbyException(JoinError.noRoom);
    }
    _befriend(code, isFriend: true);
  }

  @override
  Future<void> addPlayer(String uid) => add(uid);

  @override
  Future<void> remove(String uid) async => _befriend(uid, isFriend: false);

  @override
  Future<void> invite(String to, {required String room}) async => _change(
    () => (server.invites[to] ??= {})[uid] = FriendInvite(
      from: uid,
      room: room,
      at: server.now,
    ),
  );

  @override
  Future<void> withdraw(String to) async =>
      _change(() => server.invites[to]?.remove(uid));

  @override
  Future<void> decline(String from) async =>
      _change(() => server.invites[uid]?.remove(from));

  @override
  Future<void> declined(String to) async {
    bool isGone() => server.invites[to]?[uid] == null;
    if (!isGone()) await server.changes.stream.firstWhere((_) => isGone());
  }

  @override
  int now() => server.now;
}

class FakeLobby implements Lobby {
  FakeLobby(this.server, this.uid);

  final FakeServer server;
  final String uid;

  @override
  Future<OpenRoom> open(Club club, {required bool isFinal}) async {
    final code = 'R${server.rooms.length}';
    return server.rooms[code] = FakeRoom(code, club, uid, isFinal: isFinal);
  }

  @override
  Future<RoomLink> join(String code, Club club) async {
    final room = server.rooms[code];
    if (room == null || room.isClosed || room._joined.isCompleted) {
      throw const LobbyException(JoinError.noRoom);
    }
    FakeLink link(Side side) => FakeLink(
      RoomInfo(
        code: code,
        mySide: side,
        clubs: {Side.home: room.host, Side.away: club},
        seed: 5,
        startsAt: 0,
        isFinal: room.isFinal,
        match: 'match-$code',
        players: {Side.home: room.hostId, Side.away: uid},
      ),
    );
    room._joined.complete(link(Side.home));
    return link(Side.away);
  }
}
