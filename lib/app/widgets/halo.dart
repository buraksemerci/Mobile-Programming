import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// [child] as an object that sticks out of something of [color]: that colour
/// goes round its outline, with a thin light edge between, as the board goes
/// round the crests.
class Halo extends StatelessWidget {
  const Halo({
    super.key,
    required this.color,
    required this.child,
    this.width = 5,
    this.edge = 2.5,
  });

  final Color color;
  final Widget child;

  /// How far the colour reaches past the outline.
  final double width;

  /// The light edge inside it.
  final double edge;

  @override
  Widget build(BuildContext context) {
    Widget ring(double reach, Color colour) => Stack(
      children: [
        for (var k = 0; k < 12; k++)
          Transform.translate(
            offset: Offset(cos(k * pi / 6), sin(k * pi / 6)) * reach,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(colour, BlendMode.srcIn),
              child: child,
            ),
          ),
      ],
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ExcludeSemantics(child: ring(width, color)),
        if (edge > 0) ExcludeSemantics(child: ring(edge, FbdColors.paper)),
        child,
      ],
    );
  }
}

/// A text style with a thick outline of [color] round each letter, drawn as
/// one text, as the numbers on the board.
TextStyle outlined(TextStyle style, {double width = 6, Color? color}) =>
    style.copyWith(
      shadows: [
        for (var k = 0; k < 16; k++)
          Shadow(
            color: color ?? FbdColors.ink,
            offset: Offset(cos(k * pi / 8), sin(k * pi / 8)) * width / 2,
          ),
      ],
    );
