import 'package:flutter/foundation.dart';

import '../core/draft/auction_state.dart';
import '../core/models/side.dart';

/// A live draft between two players. The screen only knows this interface, so
/// the opponent can be the bot or another phone.
abstract interface class DraftRoom {
  Side get mySide;

  /// Three-letter club codes.
  Map<Side, String> get clubs;

  /// Whether a player may walk out. Not while another person is playing.
  bool get canLeave;

  ValueListenable<AuctionState> get state;

  /// The shared clock that [AuctionState.deadline] is measured on.
  int now();

  /// Bids for [mySide]. A bid the rules do not allow is ignored.
  Future<void> placeBid(int amount);

  void dispose();
}
