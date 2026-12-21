import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../core/draft/auction_engine.dart';
import '../../core/draft/player_pool.dart';
import '../../core/models/formation.dart';
import '../../app/widgets/score_board.dart';
import '../plan/panel_icons.dart';

/// T3 · the rules in a few numbers; the tutorial shows the rest.
class RulesTab extends StatelessWidget {
  const RulesTab({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      for (final (i, (number, text)) in [
        ('30', context.text.ruleCoins),
        ('$draftPoolSize', context.text.ruleCards),
        ('${draftPoolSize ~/ 2}', context.text.rulePlayers),
        (
          '${draftPoolSize ~/ 2 - Formation.teamSize}',
          context.text.ruleSubstitutes,
        ),
        ('${AuctionEngine.biddingMs ~/ 1000}', context.text.ruleSeconds),
        ('0', context.text.ruleFree),
      ].indexed)
        // Each rule as a number in a red medallion on an ink bar.
        StageSlide(
          from: i.isEven ? AxisDirection.left : AxisDirection.right,
          delay: i * .05,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SizedBox(
              height: 76,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Positioned(
                    left: 24,
                    right: 0,
                    top: 10,
                    height: 56,
                    child: ColoredBox(color: FbdColors.ink),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    width: 76,
                    height: 76,
                    child: CustomPaint(
                      painter: const MedalPainter(),
                      child: Center(
                        child: OutlinedNumber(number, size: 32, outline: 8),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 92,
                    right: 14,
                    top: 10,
                    height: 56,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        text,
                        maxLines: 2,
                        style: FbdText.bodyM.copyWith(
                          color: FbdColors.paper,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
