import 'club.dart';

class Friend {
  const Friend(this.uid, this.club, {this.isOnline = false});

  final String uid;
  final Club club;

  /// Has the game open right now.
  final bool isOnline;
}

/// A friend waits in [room] for me.
class FriendInvite {
  const FriendInvite({
    required this.from,
    required this.room,
    required this.at,
  });

  /// How long an invitation stands.
  static const lastsMs = 60000;

  final String from, room;
  final int at;
}

/// What the server knows of my friends.
class FriendsState {
  const FriendsState({
    this.code,
    this.friends = const [],
    this.invites = const [],
  });

  static const codeLength = 6;

  /// What others add me with; null until the server has given one.
  final String? code;
  final List<Friend> friends;
  final List<FriendInvite> invites;
}
