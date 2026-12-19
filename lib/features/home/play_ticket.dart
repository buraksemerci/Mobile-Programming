import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';

/// The ticket into a match. Tapping it tears off the stub.
class PlayTicket extends StatefulWidget {
  const PlayTicket({super.key, required this.number, required this.onTorn});

  final int number;

  /// Called once the stub is gone; the ticket is whole again afterwards.
  final Future<void> Function() onTorn;

  @override
  State<PlayTicket> createState() => _PlayTicketState();
}

class _PlayTicketState extends State<PlayTicket>
    with SingleTickerProviderStateMixin {
  static const _height = 196.0;
  static const _stubWidth = 84.0;

  late final _tear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  @override
  void dispose() {
    _tear.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    if (_tear.value > 0) return;
    HapticFeedback.heavyImpact();
    await _tear.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    await widget.onTorn();
    if (mounted) _tear.value = 0;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Play',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: _play,
      child: SizedBox(
        height: _height,
        child: Row(
          children: [
            Expanded(
              child: ClipPath(
                clipper: const _Notches(isRight: true),
                child: _main(),
              ),
            ),
            AnimatedBuilder(
              animation: _tear,
              builder: (context, child) {
                final fall = Curves.easeIn.transform(_tear.value);
                return Opacity(
                  opacity: 1 - fall,
                  child: Transform.translate(
                    offset: Offset(26, 120) * fall,
                    child: Transform.rotate(
                      angle: -14 * pi / 180 * fall,
                      child: child,
                    ),
                  ),
                );
              },
              child: ClipPath(
                clipper: const _Notches(isRight: false),
                child: _stub(),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _main() => Container(
    color: FbdColors.accent,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: FittedBox(
      child: Text(
        'PLAY',
        style: FbdText.timer.copyWith(color: FbdColors.paper),
      ),
    ),
  );

  Widget _stub() => Container(
    width: _stubWidth,
    color: FbdColors.accent,
    child: CustomPaint(
      painter: const _Perforation(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('NO.', style: FbdText.labelM.copyWith(color: FbdColors.paper)),
          Text(
            '${widget.number}',
            style: FbdText.titleL.copyWith(color: FbdColors.paper),
          ),
        ],
      ),
    ),
  );
}

/// Half a hole at both ends of the tear line.
class _Notches extends CustomClipper<Path> {
  const _Notches({required this.isRight});

  final bool isRight;

  @override
  Path getClip(Size size) {
    final x = isRight ? size.width : 0.0;
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: 10))
      ..addOval(Rect.fromCircle(center: Offset(x, size.height), radius: 10));
    return Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      holes,
    );
  }

  @override
  bool shouldReclip(_Notches oldClipper) => false;
}

class _Perforation extends CustomPainter {
  const _Perforation();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = FbdColors.paper
      ..strokeWidth = 4;
    for (var y = 16.0; y < size.height - 14; y += 11) {
      canvas.drawLine(Offset(0, y), Offset(0, y + 5), paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => false;
}
