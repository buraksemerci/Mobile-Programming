import 'package:flutter/material.dart';

import '../core/models/player_card.dart';
import '../core/models/side.dart';
import '../features/draft/draft_screen.dart';
import '../services/bot_draft_room.dart';
import 'theme.dart';
import 'widgets/fbd_button.dart';

class FootballBlindDraftApp extends StatelessWidget {
  const FootballBlindDraftApp({super.key, required this.players});

  final List<PlayerCard> players;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Football Blind Draft',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: StartScreen(players: players),
  );
}

/// Stands in for the home screen (S3) until that is built.
class StartScreen extends StatelessWidget {
  const StartScreen({super.key, required this.players});

  final List<PlayerCard> players;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            Text(
              'FOOTBALL\nBLIND DRAFT',
              style: FbdText.rating.copyWith(color: FbdColors.ink),
            ),
            const Spacer(),
            FbdButton(
              'Practice vs bot',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => DraftScreen(
                    createRoom: () => BotDraftRoom(
                      players: players,
                      clubs: const {Side.home: 'KBS', Side.away: 'YLD'},
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
