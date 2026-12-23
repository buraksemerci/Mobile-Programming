import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// How far the slanted edges of the pictures fall.
const storySlant = 16.0;

/// Lays the blocks of the story under each other with the last one in the
/// middle. [arrival] brings the last one in from below: it runs into the one
/// before it and pushes the strip up.
class StripDelegate extends MultiChildLayoutDelegate {
  StripDelegate({
    required this.first,
    required this.last,
    required this.gaps,
    required this.arrival,
    required this.strip,
  }) : super(relayout: arrival);

  static const gap = 12.0;

  /// When the new block hits the one before it, in parts of [arrival].
  static const hit = .32;

  /// The blocks that are laid out, by their number.
  final int first, last;

  /// The space above each block, from [first] on.
  final List<double> gaps;
  final Animation<double> arrival;
  final StripPlace strip;

  @override
  void performLayout(Size size) {
    final heights = <int, double>{
      for (var i = first; i <= last; i++)
        i: layoutChild(i, BoxConstraints.tightFor(width: size.width)).height,
    };
    // A block higher than the room, above a keyboard, shows its top.
    double middle(int i) => max(4, (size.height - heights[i]!) / 2);
    final top = middle(last);
    final t = arrival.value;
    var push = 0.0, below = 0.0, dent = 0.0;
    if (last > first && t < 1) {
      final before = top - gaps[last - first] - heights[last - 1]!;
      final start = middle(last - 1) + strip.carried - before;
      push = start * (1 - _push(((t - hit) / (1 - hit)).clamp(0.0, 1.0)));
      final way = max(0.0, size.height + 60 - (top + start));
      below = t < hit ? way * (1 - Curves.easeIn.transform(t / hit)) : 0;
      // The two touch before they part again.
      dent = t < hit ? 0 : gap * sin(pi * ((t - hit) / .3).clamp(0.0, 1.0));
    } else if (t < 1) {
      below = (size.height + 60 - top) * (1 - _push(t));
    }
    strip.push = push;
    positionChild(last, Offset(0, top + push + below - dent * .6));
    var y = top + push;
    for (var i = last - 1; i >= first; i--) {
      y -= gaps[i + 1 - first] + heights[i]!;
      positionChild(i, Offset(0, y - dent * .4));
    }
  }

  static double _push(double t) => const Cubic(.2, .9, .25, 1.04).transform(t);

  @override
  bool shouldRelayout(StripDelegate oldDelegate) => true;
}

/// Where the strip is, so that a tap in the middle of a push goes on from
/// there.
class StripPlace {
  double push = 0, carried = 0;
}

/// Which corner of an edge lies lower.
enum Slant { none, left, right }

/// A picture of the comic between two slanted edges.
class StoryPicture extends StatelessWidget {
  const StoryPicture({
    super.key,
    required this.height,
    required this.top,
    required this.bottom,
    required this.child,
  });

  final double height;
  final Slant top, bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: CustomPaint(
      foregroundPainter: _Frame(top, bottom),
      child: ClipPath(clipper: _Cut(top, bottom), child: child),
    ),
  );
}

Path _outline(Size size, Slant top, Slant bottom) => Path()
  ..addPolygon([
    Offset(0, top == Slant.left ? storySlant : 0),
    Offset(size.width, top == Slant.right ? storySlant : 0),
    Offset(size.width, size.height - (bottom == Slant.left ? storySlant : 0)),
    Offset(0, size.height - (bottom == Slant.right ? storySlant : 0)),
  ], true);

class _Cut extends CustomClipper<Path> {
  const _Cut(this.top, this.bottom);

  final Slant top, bottom;

  @override
  Path getClip(Size size) => _outline(size, top, bottom);

  @override
  bool shouldReclip(_Cut oldClipper) =>
      oldClipper.top != top || oldClipper.bottom != bottom;
}

class _Frame extends CustomPainter {
  const _Frame(this.top, this.bottom);

  final Slant top, bottom;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    _outline(size, top, bottom),
    Paint()
      ..color = FbdColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.miter,
  );

  @override
  bool shouldRepaint(_Frame oldDelegate) =>
      oldDelegate.top != top || oldDelegate.bottom != bottom;
}
