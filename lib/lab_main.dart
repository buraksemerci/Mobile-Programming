import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/draft/player_pool.dart';
import 'lab/transition_lab.dart';
import 'services/game_store.dart';

/// The transition lab: the real match flow against the bot, with jumps to
/// each transition, slow motion and replay. Never touches the saved game.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final players = parsePlayers(
    await rootBundle.loadString('assets/data/players.json'),
  );
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final store = GameStore(await SharedPreferences.getInstance());
  runApp(TransitionLabApp(players: players, store: store));
}
