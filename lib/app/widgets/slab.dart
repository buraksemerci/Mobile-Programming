import 'package:flutter/material.dart';

import '../theme.dart';

/// A thick printed block that things to press are made of: a lit top edge, a
/// light falling across it, dots of ink that grow to its foot, and a side it
/// goes down by when pressed.
class Slab extends StatelessWidget {
  const Slab({
    super.key,
    required this.color,
    required this.child,
    this.isDown = false,
    this.lip = 6,
  });

  final Color color;
  final Widget child;
  final bool isDown;

  /// The height of its side.
  final double lip;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: color),
    duration: const Duration(milliseconds: 160),
    builder: (context, color, _) => TweenAnimationBuilder<double>(
      tween: Tween(end: isDown ? 1 : 0),
      duration: const Duration(milliseconds: 80),
      builder: (context, down, _) => CustomPaint(
        painter: SlabPainter(color!, lip: lip, down: down),
        child: Padding(
          padding: EdgeInsets.only(bottom: lip),
          child: Transform.translate(
            offset: Offset(0, down * lip * .75),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// The same print on a bar that is not pressed, for things to stick out of.
class InkBar extends StatelessWidget {
  const InkBar({super.key, this.color = FbdColors.ink, this.grain = 1});

  final Color color;

  /// How much bigger the dots are, for something as large as the screen.
  final double grain;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: SlabPainter(color, lip: 0, grain: grain),
      child: const SizedBox.expand(),
    ),
  );
}

class SlabPainter extends CustomPainter {
  const SlabPainter(this.color, {this.lip = 6, this.down = 0, this.grain = 1});

  final Color color;
  final double lip;

  /// 0 up, 1 pressed.
  final double down;

  final double grain;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = color.computeLuminance() < .06;
    final top = down * lip * .75;
    final face = Rect.fromLTRB(0, top, size.width, size.height - lip + top);
    // Its shadow on the table, then its side.
    canvas
      ..drawRect(
        Rect.fromLTRB(3, size.height, size.width + 1, size.height + 3),
        Paint()..color = FbdColors.ink.withValues(alpha: .16),
      )
      ..drawRect(
        Rect.fromLTRB(0, face.top, size.width, size.height),
        Paint()
          ..color = Color.lerp(
            color,
            const Color(0xFF000000),
            isDark ? .5 : .36,
          )!,
      )
      ..drawRect(face, Paint()..color = color)
      ..save()
      ..clipRect(face);

    // Two bands of light, as on a glossy print.
    final slant = face.height * .55;
    final light = Paint()
      ..color = FbdColors.raised.withValues(alpha: isDark ? .05 : .1);
    for (final (at, width) in [(.1, .16), (.3, .04)]) {
      final x = face.width * at;
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x + slant, face.top),
          Offset(x + slant + face.width * width, face.top),
          Offset(x + face.width * width, face.bottom),
          Offset(x, face.bottom),
        ], true),
        light,
      );
    }

    // The dots, bigger to the foot and to the right.
    final step = 7.0 * grain;
    final dot = Paint()
      ..color = isDark
          ? FbdColors.raised.withValues(alpha: .09)
          : FbdColors.ink.withValues(alpha: .17);
    var row = 0;
    for (var y = face.bottom; y > face.top; y -= step * .87, row++) {
      final up = (face.bottom - y) / face.height;
      for (
        var x = row.isOdd ? step / 2 : 0.0;
        x < face.right + step;
        x += step
      ) {
        final r = 3.1 * grain * (.62 * x / face.width + .42 - up);
        if (r > .4) canvas.drawCircle(Offset(x, y), r, dot);
      }
    }

    canvas
      ..drawRect(
        Rect.fromLTWH(0, face.top, face.width, 2),
        Paint()..color = FbdColors.raised.withValues(alpha: isDark ? .22 : .4),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(SlabPainter old) =>
      old.color != color ||
      old.lip != lip ||
      old.down != down ||
      old.grain != grain;
}

/// What makes a [Slab] go down under the finger.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.builder});

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool isDown) builder;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _isDown = false;

  void _set(bool isDown) {
    if (widget.onTap != null || !isDown) setState(() => _isDown = isDown);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapCancel: () => _set(false),
    onTapUp: (_) => _set(false),
    onTap: widget.onTap,
    child: widget.builder(context, _isDown),
  );
}
