import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../core/models/club.dart';
import '../core/models/side.dart';
import '../core/models/team_plan.dart';
import '../core/online/bid_log.dart';
import 'room_link.dart';

/// This phone's clock, corrected to the server's.
class ServerClock {
  ServerClock(FirebaseDatabase database) {
    database.ref('.info/connected').onValue.listen((event) {
      if (event.snapshot.value == true && !_ready.isCompleted) {
        _ready.complete();
      }
    });
    database.ref('.info/serverTimeOffset').onValue.listen((event) {
      _offset = (event.snapshot.value as num? ?? 0).round();
    });
  }

  final _ready = Completer<void>();
  int _offset = 0;

  /// Completes once the server has been reached.
  Future<void> get ready => _ready.future;

  int now() => DateTime.now().millisecondsSinceEpoch + _offset;
}

/// A room in the Realtime Database, seen from one of its two players.
class FirebaseRoomLink implements RoomLink {
  FirebaseRoomLink(
    this._room,
    Map<Object?, Object?> room,
    Side side,
    this._clock,
  ) : _match = room['match']! as String,
      info = RoomInfo(
        code: _room.key!,
        mySide: side,
        clubs: {
          for (final side in Side.values)
            side: Club.fromJson(
              Map<String, dynamic>.from(
                (room['clubs']! as Map)[side.name] as Map,
              ),
            ),
        },
        seed: room['seed']! as int,
        startsAt: (room['startsAt']! as int) + dealDelayMs,
      ) {
    _watch(_room.child('bids'), _onBids);
    _watch(_room.child('ready'), _onReady);
    _watch(_room.child('walkover'), _onWalkover);
    _watch(_room.child('left/${side.other.name}'), _onRivalLeft);
    _watch(_room.root.child('.info/connected'), _onConnected);
  }

  /// From joining to the first card: time for both phones to show the clubs.
  static const dealDelayMs = 3500;

  /// How long a player may be gone. The rules check the same time.
  static const _awayMs = 15000;

  final DatabaseReference _room;
  final ServerClock _clock;

  /// Where the plans lie. Nobody can read them before both are in.
  final String _match;

  @override
  final RoomInfo info;

  final _bids = StreamController<List<LoggedBid>>();
  final _plans = Completer<Map<Side, TeamPlan>>();
  final _walkover = Completer<Side>();
  final _subscriptions = <StreamSubscription<DatabaseEvent>>[];
  Timer? _claim;
  OnDisconnect? _onDisconnect;

  DatabaseReference get _myAbsence => _room.child('left/${info.mySide.name}');

  void _watch(DatabaseReference ref, void Function(Object? value) onValue) {
    _subscriptions.add(
      ref.onValue.listen((event) => onValue(event.snapshot.value)),
    );
  }

  @override
  int now() => _clock.now();

  @override
  Stream<List<LoggedBid>> get bids => _bids.stream;

  @override
  Future<bool> sendBid({
    required int card,
    required int index,
    required int amount,
  }) async {
    try {
      await _room.child('bids/c$card/b$index').set({
        'side': info.mySide.name,
        'index': index,
        'amount': amount,
        'at': ServerValue.timestamp,
      });
      return true;
    } on FirebaseException {
      return false;
    }
  }

  void _onBids(Object? value) => _bids.add([
    if (value is Map)
      for (final MapEntry(key: card, value: bids) in value.entries)
        for (final bid in (bids as Map).values)
          LoggedBid(
            card: int.parse((card as String).substring(1)),
            index: (bid as Map)['index'] as int,
            side: Side.values.byName(bid['side'] as String),
            amount: bid['amount'] as int,
            at: bid['at'] as int,
          ),
  ]);

  @override
  Future<void> sendPlan(TeamPlan plan) async {
    final side = info.mySide.name;
    await _room.root.child('plans/$_match/$side').set({
      'room': info.code,
      'plan': plan.toJson(),
    });
    await _room.child('ready/$side').set(true);
  }

  @override
  Future<Map<Side, TeamPlan>> get plans => _plans.future;

  Future<void> _onReady(Object? value) async {
    if (value is! Map || value.length < 2 || _plans.isCompleted) return;
    final plans = (await _room.root.child('plans/$_match').get()).value! as Map;
    if (_plans.isCompleted) return;
    _plans.complete({
      for (final side in Side.values)
        side: TeamPlan.fromJson(
          Map<String, dynamic>.from((plans[side.name] as Map)['plan'] as Map),
        ),
    });
    // The match is decided; leaving now costs nothing.
    _claim?.cancel();
    await _onDisconnect?.cancel();
  }

  @override
  Future<Side> get walkover => _walkover.future;

  void _onWalkover(Object? value) {
    if (value == null || _walkover.isCompleted) return;
    _walkover.complete(Side.values.byName(value as String));
  }

  /// The server marks me as gone when it loses this phone.
  Future<void> _onConnected(Object? value) async {
    if (value != true || _plans.isCompleted) return;
    await (_onDisconnect = _myAbsence.onDisconnect()).set(
      ServerValue.timestamp,
    );
    await _myAbsence.remove();
  }

  void _onRivalLeft(Object? value) {
    _claim?.cancel();
    if (value is! int || _plans.isCompleted) return;
    _claim = Timer(
      Duration(milliseconds: math.max(0, value + _awayMs + 500 - now())),
      () => _room
          .child('walkover')
          .set(info.mySide.name)
          // Refused when the rival is back after all.
          .catchError((Object _) {}, test: (e) => e is FirebaseException),
    );
  }

  @override
  void close() {
    _claim?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _bids.close();
    // Leaving on purpose counts as being gone.
    if (!_plans.isCompleted && !_walkover.isCompleted) {
      _myAbsence.set(ServerValue.timestamp);
    }
  }
}
