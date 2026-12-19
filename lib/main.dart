import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'core/draft/player_pool.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final players = parsePlayers(
    await rootBundle.loadString('assets/data/players.json'),
  );
  runApp(FootballBlindDraftApp(players: players));
}
