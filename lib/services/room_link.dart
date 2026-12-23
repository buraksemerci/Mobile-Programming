import '../core/models/club.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/online/bid_log.dart';
import '../core/sim/penalty_duel.dart';

/// What both phones agree on before the first card.
class RoomInfo {
  const RoomInfo({
    required this.code,
    required this.mySide,
    required this.clubs,
    required this.seed,
    required this.startsAt,
    required this.isFinal,
    this.match = '',
    this.players = const {},
  });

  final String code;
  final Side mySide;
  final Map<Side, Club> clubs;

  /// Decides the cards, who opens first and the match.
  final int seed;

  /// When the first card is dealt, on the server's clock.
  final int startsAt;

  /// A final always has a winner: extra time, then penalties.
  final bool isFinal;

  /// Names this match among all others.
  final String match;

  /// Who they are for the server.
  final Map<Side, String> players;
}

/// Both players lock in a plan before each half.
enum MatchHalf { first, second }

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

  Future<void> sendPlan(MatchHalf half, TeamPlan plan);

  /// When the first of both plans for the first half was locked, on the
  /// server's clock.
  Future<int> get firstPlanAt;

  /// Both plans for [half], once both are in.
  Future<Map<Side, TeamPlan>> plans(MatchHalf half);

  /// Tells what I chose for a kick of the shoot-out, counted from 0.
  Future<void> sendZone(int kick, PenaltyZone zone);

  /// What the rival chose for [kick], once it is in.
  Future<PenaltyZone> rivalZone(int kick);

  /// The match is decided: leaving costs nothing from here on.
  void settle();

  /// Who wins because the other one stayed away.
  Future<Side> get walkover;

  void close();
}
