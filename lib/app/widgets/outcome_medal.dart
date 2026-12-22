import 'package:flutter/material.dart';

import '../../core/models/match_record.dart';
import '../text.dart';
import '../theme.dart';
import 'score_board.dart';

/// The outcome of a match as a round medal with its letter.
class OutcomeMedal extends StatelessWidget {
  const OutcomeMedal(this.outcome, {super.key, this.size = 58});

  final Outcome outcome;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (letter, fill) = switch (outcome) {
      Outcome.win => (context.text.wonShort, FbdColors.tierGold),
      Outcome.draw => (context.text.drawnShort, FbdColors.textSecondary),
      Outcome.loss => (context.text.lostShort, FbdColors.accent),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: FbdColors.ink, width: size * 5 / 58),
      ),
      child: OutlinedNumber(
        letter,
        size: size * 26 / 58,
        outline: size * 7 / 58,
      ),
    );
  }
}
