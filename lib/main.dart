import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/firebase_config.dart';
import 'app/sounds.dart';
import 'core/draft/player_pool.dart';
import 'services/firebase_friends.dart';
import 'services/firebase_leagues.dart';
import 'services/firebase_lobby.dart';
import 'services/game_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final players = parsePlayers(
    await rootBundle.loadString('assets/data/players.json'),
  );
  final store = GameStore(await SharedPreferences.getInstance());
  unawaited(Sounds.start());
  final options = firebaseOptions;
  final lobby = options == null ? null : FirebaseLobby(options);
  runApp(
    FootballBlindDraftApp(
      players: players,
      store: store,
      lobby: lobby,
      leagues: lobby == null ? null : FirebaseLeagues(lobby),
      friends: lobby == null ? null : FirebaseFriends(lobby),
    ),
  );
}
