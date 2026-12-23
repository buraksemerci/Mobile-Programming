import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../core/models/club.dart';
import '../core/models/league.dart';
import '../core/models/league_cup.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/online/bid_log.dart';
import '../core/sim/penalty_duel.dart';
import 'firebase_lobby.dart';
import 'firebase_room_link.dart';
import 'leagues.dart';
import 'lobby.dart';
import 'room_link.dart';

/// Leagues in the Firebase Realtime Database, next to the rooms. Only members
/// can read more of a league than its name; `firebase/database.rules.json`
/// checks every result against the room it was played in.
class FirebaseLeagues implements Leagues {
  FirebaseLeagues(this._lobby);

  static const _timeout = Duration(seconds: 12);

  final FirebaseLobby _lobby;
  final _random = Random.secure();

  Future<FirebaseSession> _connect() => _lobby.connect();

  DatabaseReference _ref(FirebaseSession session, String code) =>
      session.database.ref('${FirebaseLobby.root}/leagues/$code');

  Map<String, Object?> _member(Club club) => {
    'club': club.toJson(),
    'joinedAt': ServerValue.timestamp,
  };

  /// [write] with its failures as the ones of the lobby.
  Future<void> _write(
    String code,
    Future<void> Function(FirebaseSession session, DatabaseReference league)
    write,
  ) async {
    final session = await _connect();
    try {
      await write(session, _ref(session, code)).timeout(_timeout);
    } on FirebaseException {
      throw const LobbyException(JoinError.full);
    } on TimeoutException {
      throw const LobbyException(JoinError.offline);
    }
  }

  @override
  Future<String> found(String name, Club club) async {
    final session = await _connect();
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = FirebaseLobby.randomCode(_random, League.codeLength);
      try {
        await _ref(session, code)
            .set({
              'name': name,
              'owner': session.uid,
              'createdAt': ServerValue.timestamp,
              'members': {session.uid: _member(club)},
            })
            .timeout(_timeout);
        return code;
      } on FirebaseException {
        continue; // The code is taken.
      } on TimeoutException {
        break;
      }
    }
    throw const LobbyException(JoinError.offline);
  }

  @override
  Future<void> join(String code, Club club) =>
      _write(code, (session, league) async {
        if ((await league.child('name').get()).value == null) {
          throw const LobbyException(JoinError.noRoom);
        }
        final mine = league.child('members/${session.uid}');
        await mine.set(_member(club));
        // Only members see how many there are.
        final members = (await league.child('members').get()).children.length;
        if (members <= League.maxMembers) return;
        await mine.remove();
        throw const LobbyException(JoinError.full);
      });

  @override
  Future<void> leave(String code) => _write(
    code,
    (session, league) => league.child('members/${session.uid}').remove(),
  );

  @override
  Stream<League?> watch(String code) async* {
    final session = await _connect();
    yield* _ref(
      session,
      code,
    ).onValue.map((event) => _league(code, session.uid, event.snapshot.value));
  }

  @override
  Future<void> say(String code, String text) => _write(
    code,
    (session, league) => league.child('messages').push().set({
      'uid': session.uid,
      'text': text,
      'at': ServerValue.timestamp,
    }),
  );

  @override
  Future<void> call(String code, {required String room, String? to}) =>
      _write(code, (session, league) async {
        final mine = league.child('calls/${session.uid}');
        await mine.onDisconnect().remove();
        await mine.set({'room': room, 'to': to, 'at': ServerValue.timestamp});
      });

  @override
  Future<void> hangUp(String code) => _write(
    code,
    (session, league) => league.child('calls/${session.uid}').remove(),
  );

  @override
  Future<void> report(String code, LeagueResult result) => _write(
    code,
    (_, league) => league.child('results/${result.match}').set({
      'room': result.room,
      'home': result.home,
      'away': result.away,
      'homeGoals': result.homeGoals,
      'awayGoals': result.awayGoals,
      'homeWins': result.isHomeWinner,
      'cup': result.cup,
      'at': ServerValue.timestamp,
    }),
  );

  @override
  Future<PlayedMatch?> played(LeagueResult result) async {
    final session = await _connect();
    DatabaseReference ref(String path) =>
        session.database.ref('${FirebaseLobby.root}/$path');
    Future<Map<Side, TeamPlan>?> plans(MatchHalf half) async {
      final value = (await ref(
        'plans/${result.match}/${half.name}',
      ).get()).value;
      if (value is! Map || value.length < 2) return null;
      return {
        for (final side in Side.values)
          side: TeamPlan.fromJson(
            Map<String, dynamic>.from((value[side.name] as Map)['plan'] as Map),
          ),
      };
    }

    try {
      final room = (await ref('rooms/${result.room}').get().timeout(_timeout))
          .value;
      // The code may have gone to another room since.
      if (room is! Map || room['match'] != result.match) return null;
      final [before, after] = await Future.wait([
        plans(MatchHalf.first),
        plans(MatchHalf.second),
      ]).timeout(_timeout);
      if (before == null || after == null) return null;
      return PlayedMatch(
        seed: room['seed']! as int,
        isFinal: room['final'] == true,
        before: before,
        after: after,
        zones: _zones(room['bids']),
      );
    } on FirebaseException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  /// The choices of a shoot-out, kick by kick.
  static List<Map<Side, PenaltyZone>> _zones(Object? bids) => [
    if (bids is Map)
      for (
        var kick = 0;
        Side.values.every((side) => bids[zoneKey(kick, side)] != null);
        kick++
      )
        {
          for (final side in Side.values)
            side: FirebaseRoomLink.zoneOf(bids[zoneKey(kick, side)]),
        },
  ];

  @override
  Future<void> foundCup(String code) => _write(code, (session, league) {
    final cup = league.child('cup');
    return cup.set({
      'id': cup.push().key,
      'owner': session.uid,
      'players': {session.uid: ServerValue.timestamp},
    });
  });

  @override
  Future<void> joinCup(String code) => _write(
    code,
    (session, league) =>
        league.child('cup/players/${session.uid}').set(ServerValue.timestamp),
  );

  @override
  Future<void> startCup(String code, List<String> order) => _write(
    code,
    (_, league) => league.child('cup/order').set({
      for (final (i, uid) in order.indexed) 'p$i': uid,
    }),
  );

  @override
  Future<void> endCup(String code) =>
      _write(code, (_, league) => league.child('cup/done').set(true));

  static League? _league(String code, String me, Object? value) {
    if (value is! Map) return null;
    Map<String, Map<Object?, Object?>> part(String name) => {
      if (value[name] case final Map<Object?, Object?> part)
        for (final MapEntry(:key, :value) in part.entries)
          if (value is Map) key! as String: value,
    };
    final members = part('members');
    if (!members.containsKey(me)) return null;
    final results = [
      for (final MapEntry(key: match, value: result) in part('results').entries)
        LeagueResult(
          match: match,
          room: result['room']! as String,
          home: result['home']! as String,
          away: result['away']! as String,
          homeGoals: result['homeGoals']! as int,
          awayGoals: result['awayGoals']! as int,
          isHomeWinner: result['homeWins'] as bool?,
          cup: result['cup'] as String?,
          at: result['at']! as int,
        ),
    ];
    return League(
      code: code,
      name: value['name']! as String,
      me: me,
      clubs: {
        for (final MapEntry(key: uid, value: member) in members.entries)
          uid: Club.fromJson(Map<String, dynamic>.from(member['club']! as Map)),
      },
      results: results,
      messages: [
        for (final MapEntry(key: id, value: message) in part(
          'messages',
        ).entries)
          LeagueMessage(
            id: id,
            uid: message['uid']! as String,
            text: message['text']! as String,
            at: message['at']! as int,
          ),
      ],
      calls: [
        for (final MapEntry(key: from, value: call) in part('calls').entries)
          if (members.containsKey(from))
            LeagueCall(
              from: from,
              room: call['room']! as String,
              to: call['to'] as String?,
              at: call['at']! as int,
            ),
      ],
      cup: _cup(value['cup'], results),
    );
  }

  static LeagueCup? _cup(Object? value, List<LeagueResult> results) {
    if (value is! Map) return null;
    final joined = Map<String, int>.from(value['players'] as Map? ?? {});
    final order = value['order'] as Map? ?? {};
    return LeagueCup(
      id: value['id']! as String,
      owner: value['owner']! as String,
      players: joined.keys.toList()
        ..sort((a, b) => joined[a]!.compareTo(joined[b]!)),
      order: [for (var i = 0; i < order.length; i++) order['p$i']! as String],
      isDone: value['done'] == true,
      at: joined[value['owner']] ?? 0,
      results: results,
    );
  }
}
