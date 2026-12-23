import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/sim/match_result.dart';
import '../../services/game_store.dart';
import '../../services/lobby.dart';
import '../../services/room_link.dart';

/// A match both players are in.
class ArrangedMatch {
  const ArrangedMatch(this.link, {required this.isMyCall, this.onResult});

  final RoomLink link;

  /// Somebody came to my call; false when I went to his.
  final bool isMyCall;
  final ValueChanged<MatchResult>? onResult;
}

/// Tells who has to know the result of a match.
typedef Report = void Function(RoomInfo info, MatchResult result);

/// My one open call for a match: in the league, to a friend or for the cup.
/// The player goes on using the menus; [onMatch] opens the match when
/// somebody comes.
class MatchCaller extends ChangeNotifier {
  MatchCaller(this._store, this._lobby);

  final GameStore _store;
  final Lobby _lobby;

  /// Opens the match, from whatever screen is shown.
  ValueChanged<ArrangedMatch>? get onMatch => _onMatch;
  ValueChanged<ArrangedMatch>? _onMatch;
  set onMatch(ValueChanged<ArrangedMatch>? onMatch) {
    _onMatch = onMatch;
    _changed();
  }

  /// The menu is there and no match is on.
  bool get isFree => _onMatch != null && !isPlaying;

  String? _id;
  VoidCallback? _end;
  int _matches = 0;
  bool _isJoining = false, _isDisposed = false;

  /// Whom I call: `league`, or the id of a player; null while I do not.
  String? get calling => _id;

  /// On the way into somebody's room.
  bool get isJoining => _isJoining;

  /// In a match, where nothing else may come up.
  bool get isPlaying => _matches > 0;

  @override
  void dispose() {
    cancel();
    _isDisposed = true;
    super.dispose();
  }

  void _changed() {
    if (!_isDisposed) notifyListeners();
  }

  /// A match starts: my call ends and nobody disturbs.
  void enter() {
    _matches++;
    cancel();
    // It is called while a screen is built.
    scheduleMicrotask(_changed);
  }

  void leave() {
    _matches--;
    scheduleMicrotask(_changed);
  }

  /// Opens a room, tells the others with [publish] and waits. [withdraw]
  /// takes it back at the end, whatever that is; the call also ends when
  /// [refused] completes or after [limit].
  Future<void> call(
    String id, {
    required bool isFinal,
    required Future<void> Function(String room) publish,
    required Future<void> Function() withdraw,
    Future<void> Function()? refused,
    Duration limit = const Duration(minutes: 30),
    Report? report,
  }) async {
    if (isPlaying || _isJoining) return;
    cancel();
    OpenRoom? room;
    Timer? timer;
    var isOver = false, isPublished = false;
    void end() {
      if (isOver) return;
      isOver = true;
      timer?.cancel();
      room?.close();
      if (isPublished) {
        withdraw().catchError((Object _) {}, test: (e) => e is LobbyException);
      }
      if (_end == end) {
        _end = null;
        _id = null;
        _changed();
      }
    }

    _id = id;
    _end = end;
    _changed();
    try {
      final opened = room = await _lobby.open(_store.club!, isFinal: isFinal);
      if (isOver) {
        await opened.close();
        return;
      }
      unawaited(
        opened.joined.then((link) {
          if (isOver) return link.close();
          end();
          _start(link, isMyCall: true, report: report);
        }, onError: (Object _) => end()),
      );
      isPublished = true;
      await publish(opened.code);
      if (isOver) {
        // Ended while it was on its way.
        await withdraw();
        return;
      }
      timer = Timer(limit, end);
      unawaited(
        refused?.call().then((_) => end(), onError: (Object _) => end()),
      );
    } on LobbyException {
      end();
    }
  }

  void cancel() => _end?.call();

  /// Goes into the room of somebody who calls. Completes with false when he
  /// is no longer there or somebody else was first.
  Future<bool> join(String room, {Report? report}) async {
    if (isPlaying || _isJoining) return false;
    _isJoining = true;
    _changed();
    try {
      final link = await _lobby.join(room, _store.club!);
      cancel();
      _start(link, isMyCall: false, report: report);
      return true;
    } on LobbyException {
      return false;
    } finally {
      _isJoining = false;
      _changed();
    }
  }

  void _start(RoomLink link, {required bool isMyCall, Report? report}) {
    final onMatch = this.onMatch;
    if (onMatch == null || isPlaying || _isDisposed) return link.close();
    onMatch(
      ArrangedMatch(
        link,
        isMyCall: isMyCall,
        onResult: report == null ? null : (result) => report(link.info, result),
      ),
    );
  }
}
