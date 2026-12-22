// Measures how long a bid takes between two phones in a real Firebase room.
//
// Build it once and start it on two simulators. The first opens a room and
// prints its code; write that into JOIN_FILE, which both simulators can read,
// and start the second:
//   flutter build ios --simulator --debug -t tool/latency.dart \
//     --dart-define-from-file=firebase.local.json \
//     --dart-define=JOIN_FILE=/tmp/fbd-code
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/online/bid_log.dart';
import 'package:football_blind_draft/app/firebase_config.dart';
import 'package:football_blind_draft/services/firebase_lobby.dart';
import 'package:football_blind_draft/services/room_link.dart';

const _joinFile = String.fromEnvironment('JOIN_FILE');
const _rounds = 40;

void _log(String text) => debugPrint('LATENCY $text');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  final lobby = FirebaseLobby(firebaseOptions!);
  final file = File(_joinFile);
  final code = file.existsSync() ? file.readAsStringSync().trim() : '';
  final RoomLink link;
  if (code.isEmpty) {
    final room = await lobby.open(botClubs.first, isFinal: false);
    _log('code ${room.code}');
    link = await room.joined;
  } else {
    link = await lobby.join(code, botClubs.last);
  }
  _log('joined as ${link.info.mySide.name}');
  await _measure(link);
}

/// Both bid in turn, one card per round; then both at once for every card.
Future<void> _measure(RoomLink link) async {
  final me = link.info.mySide;
  final answers = <int>[];
  final arrivals = <int>[];
  final seen = <(int, int)>{};
  final sentAt = <(int, int), Stopwatch>{};
  final turn = StreamController<LoggedBid>.broadcast();

  link.bids.listen((bids) {
    for (final bid in bids) {
      if (!seen.add((bid.card, bid.index)) || bid.side == me) continue;
      arrivals.add(link.now() - bid.at);
      turn.add(bid);
    }
  });

  Future<void> send(int card, int index) async {
    final watch = sentAt[(card, index)] = Stopwatch()..start();
    final isTaken = await link.sendBid(
      card: card,
      index: index,
      amount: index + 1,
    );
    answers.add(watch.elapsedMilliseconds);
    if (!isTaken) _log('refused $card/$index');
  }

  // In turn: home opens every card, away answers.
  if (me == Side.home) {
    for (var card = 0; card < _rounds; card++) {
      final answer = turn.stream.firstWhere((bid) => bid.card == card);
      await send(card, 0);
      await answer.timeout(const Duration(seconds: 10));
    }
  } else {
    await for (final bid in turn.stream) {
      unawaited(send(bid.card, 1));
      if (bid.card == _rounds - 1) break;
    }
  }
  await Future<void>.delayed(const Duration(seconds: 2));
  _report('answer from the server', answers);
  _report('bid of the rival on screen', arrivals);

  // At once: both want the same place. Exactly one may win each time.
  var won = 0;
  final start = link.info.startsAt + 60000;
  for (var i = 0; i < 20; i++) {
    final wait = start + i * 1000 - link.now();
    if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
    if (await link.sendBid(card: 100 + i, index: 0, amount: 1)) won++;
  }
  _log('won $won of 20 bids made at the same moment');
  _log('done');
}

void _report(String what, List<int> times) {
  if (times.isEmpty) return;
  final sorted = [...times]..sort();
  int at(double share) =>
      sorted[min(sorted.length - 1, (sorted.length * share).floor())];
  _log(
    '$what: n=${sorted.length} median=${at(0.5)} p95=${at(0.95)} '
    'max=${sorted.last} ms',
  );
}
