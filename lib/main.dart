import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/firebase_config.dart';
import 'core/draft/player_pool.dart';
import 'services/firebase_lobby.dart';
import 'services/game_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final players = parsePlayers(
    await rootBundle.loadString('assets/data/players.json'),
  );
  final store = GameStore(await SharedPreferences.getInstance());
  final options = firebaseOptions;
  runApp(
    FootballBlindDraftApp(
      players: players,
      store: store,
      lobby: options == null ? null : FirebaseLobby(options),
    ),
  );
}
