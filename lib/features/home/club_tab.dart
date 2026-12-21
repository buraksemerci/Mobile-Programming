import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/score_board.dart';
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
          child: SizedBox(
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
                      _tile(store.matches.length, context.text.played),
                      _tile(store.count(Outcome.win), context.text.won),
                      _tile(store.count(Outcome.draw), context.text.drawn),
                      _tile(store.count(Outcome.loss), context.text.lost),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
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

  /// A count that sticks out of the bar, with its word under it.
  Widget _tile(int count, String label) => Expanded(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedNumber('$count', size: 38, outline: 9),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: FbdText.labelS.copyWith(color: FbdColors.disabledText),
          ),
        ),
      ],
    ),
  );
}
