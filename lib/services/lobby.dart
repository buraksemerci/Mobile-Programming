import '../core/models/club.dart';
import 'room_link.dart';

enum JoinError {
  /// Nobody has opened a room with this code.
  noRoom,
  full,

  /// One of the two phones has an older version of the game.
  version,
  offline,
}

/// Thrown when a room cannot be opened or joined.
class LobbyException implements Exception {
  const LobbyException(this.error);

  final JoinError error;
}

/// A room with one player, waiting for the friend with the code.
abstract interface class OpenRoom {
  String get code;

  /// Completes when the friend is in, with a [LobbyException] when he has
  /// another version of the game; never when the room was closed first.
  Future<RoomLink> get joined;

  Future<void> close();
}

/// Brings two phones together.
abstract interface class Lobby {
  /// A final goes to extra time and penalties when it is level.
  Future<OpenRoom> open(Club club, {required bool isFinal});

  /// Throws a [LobbyException] when there is no such room to join.
  Future<RoomLink> join(String code, Club club);
}
