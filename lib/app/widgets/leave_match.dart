import 'package:flutter/material.dart';

import '../haptics.dart';
import '../text.dart';
import '../theme.dart';
import 'fbd_button.dart';
import 'fbd_icon.dart';
import 'halo.dart';
import 'score_board.dart';
import 'slab.dart';

/// The cross of a match against the bot, where every screen has it: at the
/// top left. It asks before the match is given up.
class LeaveCross extends StatelessWidget {
  const LeaveCross({
    super.key,
    required this.onLeave,
    this.color = FbdColors.ink,
    this.hasQuestion = true,
  });

  /// What it takes from the left edge of the screen.
  static const width = 48.0;

  final VoidCallback onLeave;
  final Color color;

  /// Nothing is lost once it is over.
  final bool hasQuestion;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.text.close,
    onPressed: () async {
      if (!hasQuestion || await askToLeave(context)) onLeave();
    },
    icon: FbdIcon('close', color: color),
  );
}

/// Whether the player really wants to give the match up.
Future<bool> askToLeave(BuildContext context) async =>
    await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.text.close,
      barrierColor: const Color(0xB014293A),
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (context, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
      pageBuilder: (context, _, _) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Material(
            type: MaterialType.transparency,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: const _Question(),
            ),
          ),
        ),
      ),
    ) ??
    false;

class _Question extends StatelessWidget {
  const _Question();

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 40),
        child: CustomPaint(
          painter: const SlabPainter(FbdColors.ink, lip: 0),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 56, 18, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PlainNumber(context.text.leaveMatch, size: 26),
                ),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Pressable(
                        onTap: () {
                          Haptics.medium();
                          Navigator.pop(context, true);
                        },
                        builder: (context, isDown) => Semantics(
                          button: true,
                          child: Slab(
                            color: FbdColors.textSecondary,
                            isDown: isDown,
                            child: SizedBox(
                              height: 46,
                              child: Center(
                                child: PlainNumber(
                                  nameUpperCase(context.text.yes),
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: FbdButton(
                        context.text.no,
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      const Halo(
        color: FbdColors.ink,
        width: 7,
        child: FbdIcon('whistle', size: 76, color: FbdColors.tierGold),
      ),
    ],
  );
}
