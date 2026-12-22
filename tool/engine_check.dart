// Plays many matches between drafted squads and prints how they end.
//   dart run tool/engine_check.dart [matches]
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/engine/match_engine.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';

void main(List<String> args) {
  final n = args.isEmpty ? 300 : int.parse(args.first);
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );
  var goals = 0, sameTwice = 0;
  final watch = Stopwatch()..start();
  final byGap = <int, List<double>>{};
  for (var i = 0; i < n; i++) {
    final pool = generatePool(players, i)..shuffle(Random(i));
    final plans = {
      Side.home: bestPlan(pool.sublist(0, 8)),
      Side.away: bestPlan(pool.sublist(8)),
    };
    String play() {
      final e = MatchEngine(plans, i);
      final a = e.play();
      e.secondHalf(plans);
      final b = e.play();
      return jsonEncode([
        e.score,
        a.frames.length,
        b.frames.length,
        b.frames.last.xy.take(4).toList(),
      ]);
    }

    final once = play();
    if (i % 10 == 0 && play() == once) sameTwice++;
    final e = MatchEngine(plans, i)..play();
    e
      ..secondHalf(plans)
      ..play();
    goals += e.score[0] + e.score[1];
    double s(Side side) => teamScore(plans[side]!).total;
    final gap = (s(Side.home) - s(Side.away)).round().clamp(-8, 8);
    final points = e.score[0] > e.score[1]
        ? 1.0
        : e.score[0] == e.score[1]
        ? .5
        : 0.0;
    byGap.putIfAbsent(gap.abs(), () => []).add(gap >= 0 ? points : 1 - points);
  }
  final ms = watch.elapsedMilliseconds / (n + n / 10) / 2;
  stdout.writeln(
    'gol/mac ${(goals / n).toStringAsFixed(2)} | ayni tohum ayni mac ${sameTwice}/${(n / 10).ceil()} | yaklasik ${ms.toStringAsFixed(1)} ms/mac',
  );
  for (final k in byGap.keys.toList()..sort()) {
    final v = byGap[k]!;
    stdout.writeln(
      '  fark $k puan: ${v.length} mac, guclu taraf %${(100 * v.reduce((a, b) => a + b) / v.length).toStringAsFixed(0)}',
    );
  }
}
