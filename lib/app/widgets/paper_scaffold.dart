import 'package:flutter/material.dart';

import '../theme.dart';
import 'slab.dart';
import '../stage.dart';

/// A screen on the paper pitch, which lies under the whole app, with its
/// parts coming in from the edges (see [Stage]).
class PaperScaffold extends StatelessWidget {
  const PaperScaffold({super.key, required this.body, this.stageKey});

  final Widget body;

  /// To clear the screen before it closes.
  final GlobalKey<StageState>? stageKey;

  @override
  Widget build(BuildContext context) => Stage(
    key: stageKey,
    child: Scaffold(backgroundColor: Colors.transparent, body: body),
  );
}

/// The title of a screen: words on an ink bar, as the board.
class InkTitle extends StatelessWidget {
  const InkTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const SlabPainter(FbdColors.ink, lip: 0),
    child: Container(
      height: 64,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          nameUpperCase(text),
          style: FbdText.titleL.copyWith(
            fontSize: 34,
            height: 1,
            color: FbdColors.paper,
          ),
        ),
      ),
    ),
  );
}
