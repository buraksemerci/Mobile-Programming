import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/player_portrait.dart';

/// What the parts of the team panel are drawn as.
enum PanelIcon { shirt, tube, clipboard }

/// A small object of the team panel, wrapped by the ink of the panel and a
/// thin light edge, as the crests on the board.
class PanelIconPainter extends CustomPainter {
  const PanelIconPainter(this.icon, {required this.kit, this.fill = .7});

  final PanelIcon icon;
  final Kit kit;

  /// How full the tube is, 0 to 1.
  final double fill;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final ink = Paint()
      ..color = FbdColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    void wrap(Path path) => c
      ..drawPath(
        path,
        Paint()
          ..color = FbdColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(
        path,
        Paint()
          ..color = FbdColors.paper
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeJoin = StrokeJoin.round,
      );
    switch (icon) {
      case PanelIcon.shirt:
        // The kit's light colour, so a dark kit does not vanish in the ink.
        final shirt = kit.primary.computeLuminance() < .15
            ? kit.secondary
            : kit.primary;
        final stripe = shirt == kit.secondary ? kit.primary : kit.secondary;
        final path = Path()
          ..moveTo(.32 * w, .04 * h)
          ..quadraticBezierTo(.5 * w, .2 * h, .68 * w, .04 * h)
          ..lineTo(.98 * w, .2 * h)
          ..lineTo(.88 * w, .44 * h)
          ..lineTo(.78 * w, .38 * h)
          ..lineTo(.78 * w, .97 * h)
          ..lineTo(.22 * w, .97 * h)
          ..lineTo(.22 * w, .38 * h)
          ..lineTo(.12 * w, .44 * h)
          ..lineTo(.02 * w, .2 * h)
          ..close();
        wrap(path);
        c.drawPath(path, Paint()..color = shirt);
        c
          ..save()
          ..clipPath(path)
          ..drawRect(
            Rect.fromLTWH(.44 * w, 0, .12 * w, h),
            Paint()..color = stripe,
          )
          ..restore()
          ..drawPath(path, ink);
      case PanelIcon.tube:
        final r = Rect.fromLTWH(.28 * w, .04 * h, .44 * w, .92 * h);
        final path = Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              r,
              bottomLeft: Radius.circular(r.width / 2),
              bottomRight: Radius.circular(r.width / 2),
            ),
          );
        wrap(path);
        c
          ..drawPath(path, Paint()..color = FbdColors.raised)
          ..save()
          ..clipPath(path)
          ..drawRect(
            Rect.fromLTRB(0, r.bottom - r.height * .9 * fill, w, h),
            Paint()..color = FbdColors.tierGold,
          )
          ..drawCircle(
            Offset(w * .45, h * .66),
            2.2,
            Paint()..color = FbdColors.raised,
          )
          ..drawCircle(
            Offset(w * .56, h * .8),
            1.6,
            Paint()..color = FbdColors.raised,
          )
          ..restore()
          ..drawPath(path, ink)
          ..drawLine(
            Offset(.2 * w, r.top),
            Offset(.8 * w, r.top),
            ink..strokeWidth = 4,
          );
      case PanelIcon.clipboard:
        final board = RRect.fromRectAndRadius(
          Rect.fromLTWH(.1 * w, .12 * h, .7 * w, .84 * h),
          const Radius.circular(3),
        );
        final r = board.outerRect;
        wrap(Path()..addRRect(board));
        c.drawRRect(board, Paint()..color = FbdColors.tierBronze);
        final sheet = r.deflate(r.width * .14).translate(0, r.height * .04);
        c.drawRect(sheet, Paint()..color = FbdColors.raised);
        final line = Paint()
          ..color = FbdColors.textSecondary
          ..strokeWidth = 1.3;
        for (var k = 1; k <= 3; k++) {
          final y = sheet.top + sheet.height * (.18 + k * .2);
          c.drawLine(
            Offset(sheet.left + 3, y),
            Offset(sheet.right - 3, y),
            line,
          );
        }
        c.drawRRect(board, ink);
        final clip = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(r.center.dx, r.top + 1),
            width: r.width * .46,
            height: h * .14,
          ),
          const Radius.circular(2),
        );
        c
          ..drawRRect(clip, Paint()..color = FbdColors.tierSilver)
          ..drawRRect(clip, ink..strokeWidth = 2);
        // A pencil across the sheet.
        c
          ..save()
          ..translate(.66 * w, .58 * h)
          ..rotate(.65);
        final length = h * .78, thick = w * .15;
        final body = Rect.fromLTWH(
          -thick / 2,
          -length / 2,
          thick,
          length * .78,
        );
        c
          ..drawRect(body.inflate(2.5), Paint()..color = FbdColors.ink)
          ..drawRect(body, Paint()..color = FbdColors.tierGold)
          ..drawRect(
            Rect.fromLTWH(-thick / 2, -length / 2, thick, length * .12),
            Paint()..color = FbdColors.accent,
          );
        final tip = Path()
          ..moveTo(-thick / 2, body.bottom)
          ..lineTo(thick / 2, body.bottom)
          ..lineTo(0, length / 2)
          ..close();
        c
          ..drawPath(
            tip,
            Paint()
              ..color = FbdColors.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 5
              ..strokeJoin = StrokeJoin.round,
          )
          ..drawPath(tip, Paint()..color = FbdColors.raised)
          ..drawCircle(
            Offset(0, length / 2 - 2),
            1.6,
            Paint()..color = FbdColors.ink,
          )
          ..restore();
    }
  }

  @override
  bool shouldRepaint(PanelIconPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.kit != kit;
}

/// The red medallion that holds the team's total.
class MedalPainter extends CustomPainter {
  const MedalPainter();

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), r = min(z.width, z.height) / 2;
    c
      ..drawCircle(o, r - 1, Paint()..color = FbdColors.ink)
      ..drawCircle(o, r - 6, Paint()..color = FbdColors.accent)
      ..drawCircle(
        o,
        r - 10,
        Paint()
          ..color = const Color(0x33000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
  }

  @override
  bool shouldRepaint(MedalPainter oldDelegate) => false;
}
