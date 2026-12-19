import '../core/models/club.dart';
import 'room_link.dart';

enum JoinError {
  noRoom('No room with this code'),
  full('This room is full'),
  offline('No connection');

  const JoinError(this.message);
  final String message;
}

/// Thrown when a room cannot be opened or joined.
class LobbyException implements Exception {
  const LobbyException(this.error);

  final JoinError error;
}

/// A room with one player, waiting for the friend with the code.
abstract interface class OpenRoom {
  String get code;

  /// Completes when the friend is in; never when the room was closed first.
  Future<RoomLink> get joined;

  Future<void> close();
}

/// Brings two phones together.
abstract interface class Lobby {
  Future<OpenRoom> open(Club club);

  /// Throws a [LobbyException] when there is no such room to join.
  Future<RoomLink> join(String code, Club club);
}
