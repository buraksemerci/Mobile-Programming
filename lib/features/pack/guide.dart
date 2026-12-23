import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/halo.dart';
import '../story/story_art.dart';

/// Lights one thing on the screen, says a few words about it and lets only
/// that one be touched. It has to cover the whole screen.
class Guide extends StatefulWidget {
  const Guide({super.key, required this.target, required this.text});

  final GlobalKey target;
  final String text;

  @override
  State<Guide> createState() => _GuideState();
}

class _GuideState extends State<Guide> with TickerProviderStateMixin {
  late final _shown = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..forward();
  late final _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _shown.dispose();
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final lit = placeOnScreen(widget.target) ?? Rect.zero;
    final isBelow = lit.center.dy < screen.height / 2;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.deferToChild,
              onTap: () {},
              child: CustomPaint(
                painter: _Hole(
                  target: widget.target,
                  shown: _shown,
                  beat: _beat,
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            top: isBelow ? lit.bottom + 30 : null,
            bottom: isBelow ? null : screen.height - lit.top + 30,
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _shown,
                child: Text(
                  widget.text,
                  textAlign: TextAlign.center,
                  style: outlined(
                    FbdText.titleL.copyWith(
                      height: 1.2,
                      color: FbdColors.coinLight,
                    ),
                    width: 8,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the thing with [key] lies on the screen now.
Rect? placeOnScreen(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

class _Hole extends Spotlight {
  _Hole({required this.target, required super.shown, required super.beat})
    : super(hole: target, ring: target);

  final GlobalKey target;

  @override
  bool hitTest(Offset position) =>
      !(placeOnScreen(target)?.contains(position) ?? false);
}
