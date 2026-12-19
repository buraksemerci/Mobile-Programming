import 'package:flutter/foundation.dart';

import '../../core/draft/auction_engine.dart';
import '../../core/draft/auction_state.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../services/draft_room.dart';
import 'draft_timeline.dart';

/// Turns the room state into what the draft screen shows. Owns [room].
class DraftViewModel extends ChangeNotifier {
  DraftViewModel(this.room) : _state = room.state.value {
    room.state.addListener(_onState);
  }

  static const _engine = AuctionEngine();

  final DraftRoom room;

  AuctionState _state;
  int _lastRaise = 0;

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

  /// Who gets the card if nothing changes.
  Side get owner => state.currentPick?.side ?? state.leader ?? state.opener;

  int get minimumBid => state.bid + 1;

  bool canBid(int amount) =>
      _engine.check(state, me, amount, room.now()) == null;

  void bid(int amount) => room.placeBid(amount);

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
    final club = room.clubs[owner]!;
    return switch (state.phase) {
      AuctionPhase.sold || AuctionPhase.finished => 'Sold to $club',
      AuctionPhase.opening => owner == me ? 'You open' : '$club opens',
      AuctionPhase.bidding when state.leader == null => 'Free for $club',
      AuctionPhase.bidding => '$club leads',
    };
  }

  void _onState() {
    final next = room.state.value;
    final previousBid = next.cardIndex == _state.cardIndex ? _state.bid : 0;
    if (next.bid > previousBid) _lastRaise = next.bid - previousBid;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    room.state.removeListener(_onState);
    room.dispose();
    super.dispose();
  }
}
