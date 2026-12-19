import '../core/models/club.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/online/bid_log.dart';

/// What both phones agree on before the first card.
class RoomInfo {
  const RoomInfo({
    required this.code,
    required this.mySide,
    required this.clubs,
    required this.seed,
    required this.startsAt,
  });

  final String code;
  final Side mySide;
  final Map<Side, Club> clubs;

  /// Decides the cards, who opens first and the match.
  final int seed;

  /// When the first card is dealt, on the server's clock.
  final int startsAt;
}

/// The wire between two phones in the same room. Knows nothing of the rules of
/// the game.
abstract interface class RoomLink {
  RoomInfo get info;

  /// The server's clock.
  int now();

  /// All bids so far, again after every change.
  Stream<List<LoggedBid>> get bids;

  /// Adds a bid; its time is set by the server. Completes with false when the
  /// server refused it, because it was late or the other phone was first.
  Future<bool> sendBid({
    required int card,
    required int index,
    required int amount,
  });

  Future<void> sendPlan(TeamPlan plan);

  /// Both plans, once both are in.
  Future<Map<Side, TeamPlan>> get plans;

  /// Who wins because the other one stayed away.
  Future<Side> get walkover;

  void close();
}
