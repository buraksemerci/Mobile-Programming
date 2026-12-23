import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/club_crest.dart';
import '../../core/models/club.dart';

/// The two clubs crashing into each other: mine from below, the rival's from
/// above. [progress] runs from 0 to 1.
class VersusScene extends StatelessWidget {
  const VersusScene({
    super.key,
    required this.progress,
    required this.mine,
    required this.rival,
    this.hasNames = true,
  });

  /// The moment both halves meet.
  static const hit = 0.3;

  final double progress;
  final Club mine;
  final Club rival;
  final bool hasNames;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final slam = Curves.easeInCubic.transform(min(progress / hit, 1));
      final after = ((progress - hit) / (1 - hit)).clamp(0.0, 1.0);
      final shake = after == 0
          ? 0.0
          : sin(after * 60) * 14 * pow(1 - after, 6).toDouble();
      final flash = after == 0 ? 0.0 : pow(1 - after, 5).toDouble();
      return Transform.translate(
        offset: Offset(shake, -shake),
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (final isMine in [false, true])
              Transform.translate(
                offset: Offset(
                  0,
                  (1 - slam) * size.height * 0.62 * (isMine ? 1 : -1),
                ),
                child: ClipPath(
                  clipper: _Half(isMine: isMine),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      InkBar(
                        color: isMine ? FbdColors.ink : FbdColors.accent,
                        grain: 2.6,
                      ),
                      Align(
                        alignment: Alignment(0, isMine ? 0.55 : -0.55),
                        child: Transform.scale(
                          scale: 1 + 0.08 * after,
                          child: _club(isMine ? mine : rival, size),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (flash > 0.01)
              ColoredBox(color: FbdColors.raised.withValues(alpha: flash)),
          ],
        ),
      );
    },
  );

  Widget _club(Club club, Size size) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 16,
    children: [
      SizedBox(
        height: size.height * 0.2,
        child: ClubCrest(club, hasEdge: true),
      ),
      if (hasNames)
        Text(
          nameUpperCase(club.name),
          style: FbdText.titleL.copyWith(color: FbdColors.paper),
        ),
    ],
  );
}

/// One side of the slanted line across the screen.
class _Half extends CustomClipper<Path> {
  const _Half({required this.isMine});

  final bool isMine;

  @override
  Path getClip(Size size) {
    final slant = size.width * 0.16;
    final middle = size.height / 2;
    final edge = isMine ? size.height + 60 : -60.0;
    return Path()
      ..moveTo(-60, middle + slant)
      ..lineTo(size.width + 60, middle - slant)
      ..lineTo(size.width + 60, edge)
      ..lineTo(-60, edge)
      ..close();
  }

  @override
  bool shouldReclip(_Half oldClipper) => false;
}

/// Shows who plays whom, then moves on by itself.
class VersusScreen extends StatefulWidget {
  const VersusScreen({
    super.key,
    required this.mine,
    required this.rival,
    required this.onDone,
  });

  final Club mine;
  final Club rival;
  final VoidCallback onDone;

  @override
  State<VersusScreen> createState() => _VersusScreenState();
}

class _VersusScreenState extends State<VersusScreen>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    _animation
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone();
      })
      ..forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: FbdColors.paper,
    child: AnimatedBuilder(
      animation: _animation,
      builder: (context, _) => VersusScene(
        progress: MediaQuery.disableAnimationsOf(context)
            ? 1
            : _animation.value,
        mine: widget.mine,
        rival: widget.rival,
      ),
    ),
  );
}
