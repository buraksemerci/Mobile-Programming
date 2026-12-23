import '../core/models/club.dart';
import '../core/models/friend.dart';

/// The friends of this phone. Everything throws a `LobbyException` when it
/// cannot be done.
abstract interface class Friends {
  /// My code, my friends and their invitations after every change. As long
  /// as it is listened to, friends see [club] and that I am here.
  Stream<FriendsState> watch(Club club);

  /// Adds the player with [code]; both are friends at once.
  Future<void> add(String code);

  /// The same for one I know from the league.
  Future<void> addPlayer(String uid);

  Future<void> remove(String uid);

  Future<void> invite(String uid, {required String room});

  /// Takes back my invitation to [uid].
  Future<void> withdraw(String uid);

  /// Turns down the invitation of [uid].
  Future<void> decline(String uid);

  /// My invitation to [uid] is gone: he said no, or it was taken back.
  Future<void> declined(String uid);

  /// The server's clock.
  int now();
}
