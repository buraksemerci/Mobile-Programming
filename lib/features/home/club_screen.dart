import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/pages.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/club_stats.dart';
import '../../core/models/match_record.dart';
import '../../core/models/player_card.dart';
import '../../services/game_store.dart';
import '../match/result_screen.dart';
import 'match_row.dart';

/// S4 · my club, its record and its past matches; opens from its crest.
class ClubScreen extends StatelessWidget {
  const ClubScreen({super.key, required this.store, this.players = const []});

  final GameStore store;

  /// Every card of the game, for the names in past matches.
  final List<PlayerCard> players;

  /// A past match, on the screen it ended with.
  void _open(BuildContext context, MatchRecord match) {
    final me = match.mySide!;
    Stage.maybeOf(context)?.open(
      StageRoute<void>(
        (context) => ResultScreen(
          clubs: {me: store.club!, me.other: match.opponent},
          me: me,
          result: match.result!,
          players: {for (final card in players) card.id: card},
          onAgain: null,
          keeper: store.keeper,
          onHome: () => Navigator.pop(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PaperScaffold(
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 12),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Builder(
          builder: (context) => Padding(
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
                StageSlide(from: AxisDirection.up, delay: .05, child: _name()),
                const SizedBox(height: 10),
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
                if (store.matches.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        context.text.noMatches,
                        style: FbdText.titleM.copyWith(
                          color: FbdColors.textSecondary,
                        ),
                      ),
                    ),
                  )
                else
                  ..._past(context),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// The crest grows out of an ink bar with the name, as on the board.
  Widget _name() {
    final club = store.club!;
    const height = 120.0, width = height * ClubCrest.aspectRatio;
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 40,
            right: 0,
            top: 26,
            height: 68,
            child: CustomPaint(painter: SlabPainter(FbdColors.ink, lip: 5)),
          ),
          Positioned(
            left: 4,
            top: 0,
            child: Halo(
              color: FbdColors.ink,
              width: 6,
              edge: 3,
              child: SizedBox(
                height: height,
                width: width,
                child: ClubCrest(club, hasEdge: true),
              ),
            ),
          ),
          Positioned(
            left: width + 22,
            right: 14,
            top: 26,
            height: 68,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  nameUpperCase(club.name),
                  style: FbdText.titleL.copyWith(
                    fontSize: 30,
                    height: 1,
                    color: FbdColors.paper,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The past in numbers, then match by match, the newest first.
  List<Widget> _past(BuildContext context) {
    final stats = ClubStats.of(store.matches);
    final goals = NumberFormat('0.0', context.text.localeName);
    return [
      const SizedBox(height: 4),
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
      const SizedBox(height: 10),
      Expanded(
        child: StageSlide(
          from: AxisDirection.down,
          delay: .2,
          child: FbdPages(
            itemCount: store.matches.length,
            itemHeight: MatchRow.height,
            itemBuilder: (context, index) => MatchRow(
              store.matches[index],
              onOpen: () => _open(context, store.matches[index]),
            ),
          ),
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
          child: CustomPaint(painter: SlabPainter(FbdColors.ink, lip: 5)),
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
