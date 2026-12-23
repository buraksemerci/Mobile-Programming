import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../core/draft/auction_engine.dart';
import '../../core/draft/player_pool.dart';
import '../../core/models/formation.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../plan/panel_icons.dart';

/// The rules in a few numbers; the tutorial shows the rest.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) => PaperScaffold(
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Builder(builder: _rules),
      ),
    ),
  );

  Widget _rules(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StageSlide(
          from: AxisDirection.up,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: const Offset(-12, 0),
              child: FbdIconButton(
                'close',
                label: context.text.close,
                onPressed: () => Stage.maybeOf(context)?.close(),
              ),
            ),
          ),
        ),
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
              padding: const EdgeInsets.only(top: 10),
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
                      child: CustomPaint(
                        painter: SlabPainter(FbdColors.ink, lip: 5),
                      ),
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
    ),
  );
}
