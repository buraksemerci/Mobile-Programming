import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../core/models/club.dart';
import '../core/models/side.dart';
import 'firebase_room_link.dart';
import 'lobby.dart';
import 'room_link.dart';

/// Rooms in the Firebase Realtime Database. `firebase/database.rules.json`
/// decides who may write what.
class FirebaseLobby implements Lobby {
  FirebaseLobby(this._options);

  static const codeLength = 4;

  /// Versions of the game with different rules never meet in a room.
  static const root = 'v2';

  /// Raised with every change to the rules of the game; both phones work out
  /// the same match only with the same number.
  static const version = 5;

  static Map<String, dynamic> _clubJson(Club club) => {
    ...club.toJson(),
    'version': version,
  };

  /// Without letters that are easily mistaken for another.
  static const _letters = 'ABCDEFGHJKLMNPRSTUVYZ';
  static const _timeout = Duration(seconds: 12);

  static String randomCode(Random random, int length) => [
    for (var i = 0; i < length; i++) _letters[random.nextInt(_letters.length)],
  ].join();

  final FirebaseOptions _options;
  final _random = Random.secure();
  Future<FirebaseSession>? _session;

  /// Signs in without an account; the same identity stays on this phone.
  Future<FirebaseSession> connect() async {
    if (_session case final session?) return session;
    final session = _session = _signIn();
    try {
      return await session;
    } catch (_) {
      _session = null;
      throw const LobbyException(JoinError.offline);
    }
  }

  Future<FirebaseSession> _signIn() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: _options);
    }
    final auth = FirebaseAuth.instance;
    final user =
        auth.currentUser ??
        (await auth.signInAnonymously().timeout(_timeout)).user!;
    final database = FirebaseDatabase.instance;
    final clock = ServerClock(database);
    await clock.ready.timeout(_timeout);
    return FirebaseSession(user.uid, database, clock);
  }

  @override
  Future<OpenRoom> open(Club club, {required bool isFinal}) async {
    final session = await connect();
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = randomCode(_random, codeLength);
      final room = session.database.ref('$root/rooms/$code');
      try {
        await room
            .set({
              'host': session.uid,
              'match': session.database.ref('$root/plans').push().key,
              'seed': _random.nextInt(0x100000000),
              'final': isFinal,
              'createdAt': ServerValue.timestamp,
              'clubs': {'home': _clubJson(club)},
            })
            .timeout(_timeout);
      } on FirebaseException {
        continue; // The code is taken.
      } on TimeoutException {
        break;
      }
      return _FirebaseOpenRoom(code, room, session.clock);
    }
    throw const LobbyException(JoinError.offline);
  }

  @override
  Future<RoomLink> join(String code, Club club) async {
    final session = await connect();
    final room = session.database.ref('$root/rooms/$code');
    try {
      final before = (await room.get().timeout(_timeout)).value;
      if (before is! Map) throw const LobbyException(JoinError.noRoom);
      if (before['guest'] != null || before['host'] == session.uid) {
        throw const LobbyException(JoinError.full);
      }
      if (_versionOf(before, Side.home) != version) {
        throw const LobbyException(JoinError.version);
      }
      await room
          .update({
            'guest': session.uid,
            'clubs/away': _clubJson(club),
            'startsAt': ServerValue.timestamp,
          })
          .timeout(_timeout);
      final after = (await room.get().timeout(_timeout)).value! as Map;
      return FirebaseRoomLink(room, after, Side.away, session.clock);
    } on FirebaseException {
      throw const LobbyException(JoinError.full);
    } on TimeoutException {
      throw const LobbyException(JoinError.offline);
    }
  }
}

Object? _versionOf(Map<Object?, Object?> room, Side side) =>
    ((room['clubs']! as Map)[side.name] as Map)['version'];

class FirebaseSession {
  const FirebaseSession(this.uid, this.database, this.clock);

  final String uid;
  final FirebaseDatabase database;
  final ServerClock clock;
}

class _FirebaseOpenRoom implements OpenRoom {
  _FirebaseOpenRoom(this.code, this._room, ServerClock clock) {
    _startsAt = _room.child('startsAt').onValue.listen((event) async {
      if (event.snapshot.value == null) return;
      await _startsAt.cancel();
      final room = (await _room.get()).value! as Map;
      if (_versionOf(room, Side.away) == FirebaseLobby.version) {
        _joined.complete(FirebaseRoomLink(_room, room, Side.home, clock));
      } else {
        _joined.completeError(const LobbyException(JoinError.version));
      }
    });
  }

  @override
  final String code;

  final DatabaseReference _room;
  final _joined = Completer<RoomLink>();
  late final StreamSubscription<DatabaseEvent> _startsAt;

  @override
  Future<RoomLink> get joined => _joined.future;

  @override
  Future<void> close() => _startsAt.cancel();
}
