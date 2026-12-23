import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../core/models/friend.dart';
import '../../services/friends.dart';
import '../../services/game_store.dart';
import '../../services/lobby.dart';
import 'match_caller.dart';

/// My friends and what they want from me.
class FriendsModel extends ChangeNotifier {
  FriendsModel(this._store, this._friends, this.caller) {
    _store.addListener(_watch);
    _watch();
  }

  final GameStore _store;
  final Friends _friends;
  final MatchCaller caller;

  StreamSubscription<FriendsState>? _changes;
  Timer? _expiry, _retry;
  FriendsState _state = const FriendsState();

  /// Rooms I have answered.
  final _answered = <String>{};

  String? get code => _state.code;

  /// Who is here comes first.
  List<Friend> get friends => _state.friends;

  bool isFriend(String uid) => friends.any((friend) => friend.uid == uid);

  @override
  void dispose() {
    _store.removeListener(_watch);
    _changes?.cancel();
    _expiry?.cancel();
    _retry?.cancel();
    super.dispose();
  }

  /// Starts once there is a club to show.
  void _watch() {
    final club = _store.club;
    if (_changes != null || club == null || !_store.isTutorialDone) return;
    _changes = _friends
        .watch(club)
        .listen(
          (state) {
            final before = invite?.$2.room;
            _state = FriendsState(
              code: state.code,
              friends: [...state.friends]..sort(_order),
              invites: state.invites,
            );
            _waitForExpiry();
            final asked = invite?.$2.room;
            if (asked != null && asked != before && caller.isFree) {
              Haptics.heavy();
              Sounds.play(Sound.notice);
            }
            notifyListeners();
          },
          // Offline: another try a little later.
          onError: (Object _) {
            _changes?.cancel();
            _changes = null;
            _retry?.cancel();
            _retry = Timer(const Duration(seconds: 8), _watch);
          },
        );
  }

  static int _order(Friend a, Friend b) => a.isOnline == b.isOnline
      ? a.club.name.compareTo(b.club.name)
      : a.isOnline
      ? -1
      : 1;

  /// Throws a [LobbyException] when nobody has this code.
  Future<void> add(String code) => _friends.add(code);

  Future<void> addPlayer(String uid) => _quietly(_friends.addPlayer(uid));

  Future<void> remove(String uid) => _quietly(_friends.remove(uid));

  Future<void> _quietly(Future<void> action) =>
      action.catchError((Object _) {}, test: (e) => e is LobbyException);

  /// The friend who wants a match right now.
  (Friend, FriendInvite)? get invite {
    for (final invite in _state.invites) {
      if (_answered.contains(invite.room)) continue;
      if (_friends.now() >= invite.at + FriendInvite.lastsMs) continue;
      for (final friend in friends) {
        if (friend.uid == invite.from) return (friend, invite);
      }
    }
    return null;
  }

  void _waitForExpiry() {
    _expiry?.cancel();
    if (invite case (_, final invite)?) {
      _expiry = Timer(
        Duration(
          milliseconds: invite.at + FriendInvite.lastsMs - _friends.now() + 50,
        ),
        notifyListeners,
      );
    }
  }

  void decline(FriendInvite invite) {
    _answered.add(invite.room);
    notifyListeners();
    _quietly(_friends.decline(invite.from));
  }

  void accept(FriendInvite invite) {
    _answered.add(invite.room);
    notifyListeners();
    caller.join(invite.room);
  }

  /// Asks a friend for a match, or takes it back when I already do.
  void toggleInvite(Friend friend, {bool isFinal = false}) {
    if (caller.calling == friend.uid) return caller.cancel();
    caller.call(
      friend.uid,
      isFinal: isFinal,
      publish: (room) => _friends.invite(friend.uid, room: room),
      withdraw: () => _friends.withdraw(friend.uid),
      refused: () => _friends.declined(friend.uid),
      limit: const Duration(milliseconds: FriendInvite.lastsMs),
    );
  }
}
