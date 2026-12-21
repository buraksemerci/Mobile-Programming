import '../models/player_card.dart';
import '../models/side.dart';

enum AuctionPhase {
  /// Only the opener may bid.
  opening,

  /// Both may bid; every bid restarts the window.
  bidding,

  /// The card has an owner; the next one is not open yet.
  sold,

  /// Both squads are full.
  finished,
}

/// A card that has found its owner. [auto] marks cards handed over because the
/// other squad was already full.
class DraftPick {
  const DraftPick({
    required this.card,
    required this.side,
    required this.price,
    this.auto = false,
  });

  factory DraftPick.fromJson(Map<String, dynamic> json) => DraftPick(
    card: PlayerCard.fromJson(Map<String, dynamic>.from(json['card'] as Map)),
    side: Side.values.byName(json['side'] as String),
    price: json['price'] as int,
    auto: json['auto'] as bool,
  );

  final PlayerCard card;
  final Side side;
  final int price;
  final bool auto;

  Map<String, dynamic> toJson() => {
    'card': card.toJson(),
    'side': side.name,
    'price': price,
    'auto': auto,
  };
}

/// Immutable snapshot of a draft. Online, this is the shared room document, so
/// both phones always draw the same state. Times are milliseconds since epoch
/// on the shared clock.
class AuctionState {
  const AuctionState({
    required this.pool,
    required this.cardIndex,
    required this.opener,
    required this.phase,
    required this.deadline,
    required this.coins,
    this.picks = const [],
    this.leader,
    this.bid = 0,
    this.passed = const {},
  });

  factory AuctionState.fromJson(Map<String, dynamic> json) => AuctionState(
    pool: [
      for (final card in json['pool'] as List)
        PlayerCard.fromJson(Map<String, dynamic>.from(card as Map)),
    ],
    cardIndex: json['cardIndex'] as int,
    opener: Side.values.byName(json['opener'] as String),
    phase: AuctionPhase.values.byName(json['phase'] as String),
    deadline: json['deadline'] as int,
    coins: {
      for (final side in Side.values)
        side: (json['coins'] as Map)[side.name] as int,
    },
    picks: [
      for (final pick in json['picks'] as List)
        DraftPick.fromJson(Map<String, dynamic>.from(pick as Map)),
    ],
    leader: json['leader'] == null
        ? null
        : Side.values.byName(json['leader'] as String),
    bid: json['bid'] as int,
    passed: {
      for (final side in json['passed'] as List)
        Side.values.byName(side as String),
    },
  );

  /// All cards in draft order. The UI must only show [card].
  final List<PlayerCard> pool;
  final int cardIndex;
  final Side opener;
  final AuctionPhase phase;
  final int deadline;
  final Map<Side, int> coins;
  final List<DraftPick> picks;

  /// Who made the last bid on the current card, and how much it was.
  final Side? leader;
  final int bid;
  final Set<Side> passed;

  /// Players each club ends up with, substitutes included.
  int get squadSize => pool.length ~/ 2;

  PlayerCard get card => pool[cardIndex];

  /// The result for the open card, once it is sold.
  DraftPick? get currentPick =>
      picks.where((pick) => pick.card == card).firstOrNull;

  List<PlayerCard> squad(Side side) => [
    for (final pick in picks)
      if (pick.side == side) pick.card,
  ];

  AuctionState copyWith({
    int? cardIndex,
    Side? opener,
    AuctionPhase? phase,
    int? deadline,
    Map<Side, int>? coins,
    List<DraftPick>? picks,
    Side? Function()? leader,
    int? bid,
    Set<Side>? passed,
  }) => AuctionState(
    pool: pool,
    cardIndex: cardIndex ?? this.cardIndex,
    opener: opener ?? this.opener,
    phase: phase ?? this.phase,
    deadline: deadline ?? this.deadline,
    coins: coins ?? this.coins,
    picks: picks ?? this.picks,
    leader: leader == null ? this.leader : leader(),
    bid: bid ?? this.bid,
    passed: passed ?? this.passed,
  );

  Map<String, dynamic> toJson() => {
    'pool': [for (final card in pool) card.toJson()],
    'cardIndex': cardIndex,
    'opener': opener.name,
    'phase': phase.name,
    'deadline': deadline,
    'coins': {for (final side in Side.values) side.name: coins[side]},
    'picks': [for (final pick in picks) pick.toJson()],
    'leader': leader?.name,
    'bid': bid,
    'passed': [for (final side in passed) side.name],
  };
}
