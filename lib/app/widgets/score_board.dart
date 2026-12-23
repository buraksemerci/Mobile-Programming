import 'package:flutter/material.dart';

import '../../core/models/club.dart';
import '../theme.dart';
import 'club_crest.dart';
import 'slab.dart';

/// The match board: an ink bar that runs under both crests and wraps round
/// them, as round the score that grows out of it. Drawn at 112 high; [inside]
/// is laid out between the crests.
class ScoreBoard extends StatelessWidget {
  const ScoreBoard({
    super.key,
    required this.left,
    required this.right,
    this.inside,
    this.leftTurn = 0,
    this.rightTurn = 0,
    this.children = const [],
  });

  static const height = 112.0;

  /// Where [inside] goes: the bar between the crests.
  static const barTop = 26.0, barHeight = 64.0, besideCrest = 82.0;

  final Club left;
  final Club right;
  final Widget? inside;

  /// How far each crest is turned, for a shake when its side scores.
  final double leftTurn;
  final double rightTurn;

  /// More on the board, laid out in its 112 high frame.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    clipBehavior: Clip.none,
    children: [
      const Positioned(
        left: 24,
        right: 24,
        top: barTop,
        height: barHeight,
        child: InkBar(),
      ),
      for (final (club, isLeft) in [(left, true), (right, false)])
        Positioned(
          left: isLeft ? 12 : null,
          right: isLeft ? null : 12,
          top: 18,
          child: Transform.scale(
            scale: 1.17,
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                FbdColors.ink,
                BlendMode.srcIn,
              ),
              child: SizedBox(
                width: 62,
                height: 74,
                child: ClubCrest(club, hasEdge: true),
              ),
            ),
          ),
        ),
      for (final (club, isLeft, turn) in [
        (left, true, leftTurn),
        (right, false, rightTurn),
      ])
        Positioned(
          left: isLeft ? 12 : null,
          right: isLeft ? null : 12,
          top: 18,
          child: Transform.rotate(
            angle: turn,
            child: SizedBox(
              width: 62,
              height: 74,
              child: ClubCrest(club, hasEdge: true),
            ),
          ),
        ),
      if (inside case final inside?)
        Positioned(
          left: besideCrest,
          right: besideCrest,
          top: barTop,
          height: barHeight,
          child: inside,
        ),
      ...children,
    ],
  );
}

/// A number that lies on one flat colour: no outline.
class PlainNumber extends StatelessWidget {
  const PlainNumber(
    this.text, {
    super.key,
    required this.size,
    this.color = FbdColors.paper,
  });

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: FbdText.titleL.copyWith(fontSize: size, height: 1, color: color),
  );
}

/// A number as on the board: light, with a thick ink outline. Only for what
/// sticks out of its bar or stands over a moving scene.
class OutlinedNumber extends StatelessWidget {
  const OutlinedNumber(
    this.text, {
    super.key,
    required this.size,
    this.color = FbdColors.paper,
    this.outline = 12,
  });

  final String text;
  final double size;
  final Color color;
  final double outline;

  @override
  Widget build(BuildContext context) {
    final style = FbdText.titleL.copyWith(fontSize: size, height: 1);
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = outline
              ..strokeJoin = StrokeJoin.round
              ..color = FbdColors.ink,
          ),
        ),
        Text(text, style: style.copyWith(color: color)),
      ],
    );
  }
}
