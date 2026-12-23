import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../core/models/club.dart';
import '../core/models/friend.dart';
import 'firebase_lobby.dart';
import 'friends.dart';
import 'lobby.dart';

/// Friends in the Firebase Realtime Database: a card for every player with
/// his club and code, and who is friends with whom.
class FirebaseFriends implements Friends {
  FirebaseFriends(this._lobby);

  static const _timeout = Duration(seconds: 12);

  final FirebaseLobby _lobby;
  final _random = Random.secure();
  FirebaseSession? _session;

  @override
  int now() => _session?.clock.now() ?? DateTime.now().millisecondsSinceEpoch;

  Future<FirebaseSession> _connect() async => _session = await _lobby.connect();

  Future<void> _write(
    Future<void> Function(FirebaseSession session, DatabaseReference root)
    write,
  ) async {
    final session = await _connect();
    try {
      await write(
        session,
        session.database.ref(FirebaseLobby.root),
      ).timeout(_timeout);
    } on FirebaseException {
      throw const LobbyException(JoinError.full);
    } on TimeoutException {
      throw const LobbyException(JoinError.offline);
    }
  }

  @override
  Stream<FriendsState> watch(Club club) {
    late final StreamController<FriendsState> out;
    final changes = <StreamSubscription<DatabaseEvent>>[];
    final cards = <String, StreamSubscription<DatabaseEvent>>{};
    final friends = <String, Friend>{};
    var invites = <FriendInvite>[];
    String? code;

    void show() {
      if (out.isClosed) return;
      out.add(
        FriendsState(
          code: code,
          friends: friends.values.toList(),
          invites: invites,
        ),
      );
    }

    void listen(DatabaseReference ref, void Function(Object? value) onValue) =>
        changes.add(
          ref.onValue.listen(
            (event) => onValue(event.snapshot.value),
            onError: out.addError,
          ),
        );

    Future<void> start() async {
      try {
        final session = await _connect();
        final root = session.database.ref(FirebaseLobby.root);
        final me = root.child('players/${session.uid}');
        code = await _card(session, root, me, club).timeout(_timeout);
        if (out.isClosed || !out.hasListener) return;
        // Here as long as the server hears from this phone.
        listen(session.database.ref('.info/connected'), (value) {
          if (value != true) return;
          final online = me.child('online');
          online
              .onDisconnect()
              .remove()
              .then((_) => online.set(true))
              .catchError((Object _) {}, test: (e) => e is FirebaseException);
        });
        listen(root.child('friends/${session.uid}'), (value) {
          final uids = <String>{if (value is Map) ...value.keys.cast<String>()};
          for (final uid in cards.keys.toList()) {
            if (uids.contains(uid)) continue;
            cards.remove(uid)!.cancel();
            friends.remove(uid);
          }
          for (final uid in uids) {
            cards[uid] ??= root.child('players/$uid').onValue.listen((event) {
              final card = event.snapshot.value;
              if (card is! Map || !cards.containsKey(uid)) return;
              friends[uid] = Friend(
                uid,
                Club.fromJson(Map<String, dynamic>.from(card['club']! as Map)),
                isOnline: card['online'] == true,
              );
              show();
            }, onError: (Object _) {});
          }
          show();
        });
        listen(root.child('invites/${session.uid}'), (value) {
          invites = [
            if (value is Map)
              for (final MapEntry(key: from, value: invite) in value.entries)
                FriendInvite(
                  from: from as String,
                  room: (invite as Map)['room']! as String,
                  at: invite['at']! as int,
                ),
          ];
          show();
        });
      } on Exception catch (error) {
        if (!out.isClosed) out.addError(error);
      }
    }

    out = StreamController(
      onListen: start,
      onCancel: () {
        for (final change in [...changes, ...cards.values]) {
          change.cancel();
        }
      },
    );
    return out.stream;
  }

  /// Writes my club on my card and gives it a code the first time.
  Future<String> _card(
    FirebaseSession session,
    DatabaseReference root,
    DatabaseReference me,
    Club club,
  ) async {
    var code = (await me.child('code').get()).value as String?;
    for (var attempt = 0; code == null && attempt < 5; attempt++) {
      final next = FirebaseLobby.randomCode(_random, FriendsState.codeLength);
      try {
        await root.child('friendCodes/$next').set(session.uid);
        code = next;
      } on FirebaseException {
        continue; // The code is taken.
      }
    }
    if (code == null) throw const LobbyException(JoinError.offline);
    await me.update({'code': code, 'club': club.toJson()});
    return code;
  }

  @override
  Future<void> add(String code) => _write((session, root) async {
    final uid = (await root.child('friendCodes/$code').get()).value;
    if (uid is! String || uid == session.uid) {
      throw const LobbyException(JoinError.noRoom);
    }
    await _befriend(session, root, uid, isFriend: true);
  });

  @override
  Future<void> addPlayer(String uid) =>
      _write((session, root) => _befriend(session, root, uid, isFriend: true));

  @override
  Future<void> remove(String uid) =>
      _write((session, root) => _befriend(session, root, uid, isFriend: false));

  Future<void> _befriend(
    FirebaseSession session,
    DatabaseReference root,
    String uid, {
    required bool isFriend,
  }) => root.child('friends').update({
    '${session.uid}/$uid': isFriend ? true : null,
    '$uid/${session.uid}': isFriend ? true : null,
  });

  @override
  Future<void> invite(String uid, {required String room}) =>
      _write((session, root) async {
        final invite = root.child('invites/$uid/${session.uid}');
        await invite.onDisconnect().remove();
        await invite.set({'room': room, 'at': ServerValue.timestamp});
      });

  @override
  Future<void> withdraw(String uid) => _write(
    (session, root) => root.child('invites/$uid/${session.uid}').remove(),
  );

  @override
  Future<void> decline(String uid) => _write(
    (session, root) => root.child('invites/${session.uid}/$uid').remove(),
  );

  @override
  Future<void> declined(String uid) async {
    final session = await _connect();
    await session.database
        .ref('${FirebaseLobby.root}/invites/$uid/${session.uid}')
        .onValue
        .firstWhere((event) => event.snapshot.value == null);
  }
}
