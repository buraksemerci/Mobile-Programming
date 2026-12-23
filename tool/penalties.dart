// Plays the penalty shoot-out over and over, on its own:
//   flutter run -d web-server --web-port=8090 -t tool/penalties.dart
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:football_blind_draft/app/pitch_theme.dart';
import 'package:football_blind_draft/app/text.dart';
import 'package:football_blind_draft/app/theme.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/player_card.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/features/match/penalty_kicks.dart';
import 'package:football_blind_draft/features/match/penalty_shootout.dart';

/// Home and away in turn; the series goes past five.
const _scored = [
  true, true, false, true, true, false, true, //
  true, true, true, true, true, true, false,
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final players = parsePlayers(
    await rootBundle.loadString('assets/data/players.json'),
  );
  final kicks = [
    for (final (i, scored) in _scored.indexed)
      PenaltyKick(
        i.isEven ? Side.home : Side.away,
        players[i].id,
        scored: scored,
      ),
  ];
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      localizationsDelegates: AppText.localizationsDelegates,
      supportedLocales: AppText.supportedLocales,
      home: _Preview(
        kicks: kicks,
        players: {for (final card in players) card.id: card},
      ),
    ),
  );
}

class _Preview extends StatefulWidget {
  const _Preview({required this.kicks, required this.players});

  final List<PenaltyKick> kicks;
  final Map<String, PlayerCard> players;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _ms = 0;

  double get _loopMs => PenaltyClock.lengthMs(widget.kicks.length) + 1000;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      setState(() => _ms = elapsed.inMicroseconds / 1000 % _loopMs);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SizedBox(
        width: 370,
        height: 549,
        child: PenaltyShootout(
          clubs: {
            Side.home: Club(
              name: 'Kuzey Boğaz SK',
              code: 'KBS',
              crest: starterCrests.first,
            ),
            Side.away: botClubs.first,
          },
          me: Side.home,
          kicks: widget.kicks,
          players: widget.players,
          theme: PitchTheme.pine,
          ms: _ms,
        ),
      ),
    ),
  );
}
