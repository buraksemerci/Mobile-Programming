import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/club.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';
import 'scoreboard.dart';

/// S9 · who won, after penalties when there were any.
class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.clubs,
    required this.me,
    required this.result,
    required this.onAgain,
    required this.onHome,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final MatchResult result;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final isWon = result.winner == me;
    return Scaffold(
      body: TableView(
        builder: (context, size) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Container(
                color: isWon ? FbdColors.ink : FbdColors.accent,
                padding: const EdgeInsets.all(20),
                child: Column(
                  spacing: 20,
                  children: [
                    FittedBox(
                      child: Text(
                        isWon ? 'YOU WIN' : 'YOU LOSE',
                        style: FbdText.timer.copyWith(color: FbdColors.paper),
                      ),
                    ),
                    Scoreboard(clubs: clubs, me: me, result: result),
                  ],
                ),
              ),
              if (result.penalties.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: FbdColors.raised,
                    border: Border.all(color: FbdColors.ink, width: 2),
                  ),
                  child: PenaltyDots(
                    clubs: clubs,
                    me: me,
                    kicks: result.penalties,
                  ),
                ),
              const Spacer(),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: FbdButton(
                      'Home',
                      style: FbdButtonStyle.tertiary,
                      onPressed: onHome,
                    ),
                  ),
                  Expanded(child: FbdButton('Play again', onPressed: onAgain)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
