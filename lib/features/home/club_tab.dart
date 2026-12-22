import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/outcome_medal.dart';
import '../../app/widgets/score_board.dart';
import '../../core/models/club_stats.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';
import '../team/club_screen.dart';

/// T1 · my club and its record.
class ClubTab extends StatelessWidget {
  const ClubTab({super.key, required this.store});

  final GameStore store;

  @override
  Widget build(BuildContext context) {
    final club = store.club!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        // The crest stands on an ink bar with the name, as on the board.
        StageSlide(
          from: AxisDirection.up,
          child: SizedBox(
            height: 250,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 170,
                  height: 64,
                  child: ColoredBox(color: FbdColors.ink),
                ),
                Positioned(
                  top: 0,
                  child: Halo(
                    color: FbdColors.ink,
                    width: 7,
                    edge: 3,
                    child: SizedBox(
                      height: 180,
                      width: 180 * ClubCrest.aspectRatio,
                      child: ClubCrest(club, hasEdge: true),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 190,
                  height: 44,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        nameUpperCase(club.name),
                        style: outlined(
                          FbdText.titleL.copyWith(
                            fontSize: 30,
                            height: 1,
                            color: FbdColors.paper,
                          ),
                          width: 7,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        StageSlide(
          from: AxisDirection.left,
          delay: .1,
          child: _bar([
            ('${store.matches.length}', context.text.played),
            ('${store.count(Outcome.win)}', context.text.won),
            ('${store.count(Outcome.draw)}', context.text.drawn),
            ('${store.count(Outcome.loss)}', context.text.lost),
          ]),
        ),
        if (store.matches.isNotEmpty) ..._past(context),
        const SizedBox(height: 28),
        StageSlide(
          from: AxisDirection.down,
          delay: .2,
          child: FbdButton(
            context.text.editClub,
            style: FbdButtonStyle.secondary,
            icon: const FbdIcon('club', size: 40, color: FbdColors.paper),
            onPressed: () => Stage.maybeOf(context)?.open(
              StageRoute<void>(
                (context) => ClubScreen(
                  club: club,
                  onSaved: (club) {
                    store.saveClub(club.withPitch(store.club!.pitch));
                    Navigator.pop(context);
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The past in numbers and the last five matches, the newest at the right.
  List<Widget> _past(BuildContext context) {
    final stats = ClubStats.of(store.matches);
    final goals = NumberFormat('0.0', context.text.localeName);
    return [
      const SizedBox(height: 14),
      StageSlide(
        from: AxisDirection.right,
        delay: .15,
        child: _bar([
          (goals.format(stats.goalsPerMatch), context.text.goalsPerMatch),
          ('${stats.cleanSheets}', context.text.cleanSheets),
          ('${stats.longestRun}', context.text.longestRun),
          (
            switch (stats.biggestWin) {
              (final scored, final conceded) => '$scored–$conceded',
              null => '–',
            },
            context.text.biggestWin,
          ),
        ]),
      ),
      const SizedBox(height: 18),
      StageSlide(
        from: AxisDirection.left,
        delay: .2,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            for (final outcome in stats.form) OutcomeMedal(outcome, size: 48),
          ],
        ),
      ),
    ];
  }

  /// Numbers that stick out of an ink bar, each with its word under it.
  Widget _bar(List<(String, String)> tiles) => SizedBox(
    height: 84,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 14,
          height: 56,
          child: ColoredBox(color: FbdColors.ink),
        ),
        Positioned.fill(
          child: Row(
            children: [
              for (final (number, label) in tiles) _tile(number, label),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tile(String number, String label) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedNumber(number, size: 38, outline: 9),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: FbdText.labelS.copyWith(color: FbdColors.disabledText),
            ),
          ),
        ],
      ),
    ),
  );
}
