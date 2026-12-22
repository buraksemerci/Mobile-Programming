import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

import '../../core/draft/auction_engine.dart';
import '../../core/draft/auction_state.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../services/match_room.dart';
import 'draft_timeline.dart';

/// Turns the room state into what the draft screen shows.
class DraftViewModel extends ChangeNotifier {
  DraftViewModel(this.room) : _state = room.state.value {
    room.state.addListener(_onState);
  }

  static const _engine = AuctionEngine();

  final MatchRoom room;

  AuctionState _state;
  int _lastRaise = 0;
  Side? _arrowFrom;
  int _arrowSince = 0;

  AuctionState get state => _state;
  Side get me => room.mySide;

  DraftTimeline get timeline => DraftTimeline(state, room.now());

  PlayerCard get card => state.card;
  int get cardNumber => state.cardIndex + 1;
  int get cardCount => state.pool.length;
  int get myCoins => state.coins[me]!;

  bool get isFinished => state.phase == AuctionPhase.finished;
  bool get isSold => state.phase == AuctionPhase.sold;

  /// How much the last bid added. Big raises hit the table harder.
  int get lastRaise => _lastRaise;

  /// How long the arrow takes round the frame to its new side.
  static const arrowMs = 900;

  /// Where the arrow of the bezel stands: 0 at the top of the table, 0.5 at
  /// the bottom, counted clockwise round the card. When the card turns to the
  /// other side it runs round, passes the middle a little and settles.
  double get arrowAt {
    double sideAt(Side side) => side == me ? .5 : 0;
    final to = sideAt(owner);
    final from = _arrowFrom;
    if (from == null || from == owner) return to;
    final u = ((room.now() - _arrowSince) / arrowMs).clamp(0.0, 1.0);
    // Glides round, passes the middle by a hair and comes back to it.
    const past = .035;
    final f = u < .75
        ? Curves.easeInOutCubic.transform(u / .75) * (1 + past)
        : 1 + past - past * Curves.easeOutCubic.transform((u - .75) / .25);
    final start = sideAt(from);
    return (start + .5 * f) % 1;
  }

  /// Who gets the card if nothing changes.
  Side get owner => state.currentPick?.side ?? state.leader ?? state.opener;

  int get minimumBid => state.bid + 1;

  bool canBid(int amount) =>
      _engine.check(state, me, amount, room.now()) == null;

  void bid(int amount) => room.placeBid(amount);

  /// Seconds in the current window, one notch each on the bezel.
  int get windowSeconds => (_windowMs / 1000).round();

  int get _windowMs => state.phase == AuctionPhase.opening
      ? AuctionEngine.openingMs
      : AuctionEngine.biddingMs;

  int get remainingMs => isSold || isFinished
      ? 0
      : (state.deadline - room.now()).clamp(0, _windowMs);

  /// Share of the current countdown that is left, 0 to 1.
  double get remainingShare => remainingMs / _windowMs;

  /// The last two seconds before the card is sold.
  bool get isUrgent =>
      state.phase == AuctionPhase.bidding &&
      remainingMs > 0 &&
      remainingMs <= 2000;

  String get statusText {
    final club = room.clubs[owner]!.code;
    return switch (state.phase) {
      AuctionPhase.sold || AuctionPhase.finished => 'Sold to $club',
      AuctionPhase.opening => owner == me ? 'You open' : '$club opens',
      AuctionPhase.bidding when state.leader == null => 'Free for $club',
      AuctionPhase.bidding => '$club leads',
    };
  }

  void _onState() {
    final next = room.state.value;
    final ownerBefore = owner;
    final sameCard = next.cardIndex == _state.cardIndex;
    final previousBid = sameCard ? _state.bid : 0;
    if (next.bid > previousBid) _lastRaise = next.bid - previousBid;
    _state = next;
    if (!sameCard) {
      _arrowFrom = null;
    } else if (owner != ownerBefore) {
      _arrowFrom = ownerBefore;
      _arrowSince = room.now();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    room.state.removeListener(_onState);
    super.dispose();
  }
}
