import 'dart:math';
import 'dart:ui' show Tangent;

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import 'draft_view_model.dart';

/// Club code and coins, to the left and right of the crest.
class ClubInfo extends StatelessWidget {
  const ClubInfo({
    super.key,
    required this.club,
    required this.coins,
    required this.color,
  });

  final String club;
  final int coins;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$club, $coins coins',
    excludeSemantics: true,
    child: Row(
      spacing: 8,
      children: [
        Text(club, style: FbdText.titleL.copyWith(color: color)),
        const Spacer(),
        const Coin(),
        Text('$coins', style: FbdText.titleL.copyWith(color: color)),
      ],
    ),
  );
}

/// A gold coin with a raised rim and the star of the game on it.
class Coin extends StatelessWidget {
  const Coin({super.key, this.size = 24, this.turn = 0});

  final double size;

  /// How often the coin has spun around, for coins in flight.
  final double turn;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _CoinPainter(turn));
}

class _CoinPainter extends CustomPainter {
  const _CoinPainter(this.turn);

  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    // Edge-on the coin is a thin bar, never nothing.
    final width = max(cos(turn * 2 * pi).abs(), 0.16);
    Rect face(double share) => Rect.fromCenter(
      center: Offset(0, -radius * 0.07),
      width: 2 * radius * share * width,
      height: 2 * radius * share,
    );

    canvas
      ..save()
      ..translate(radius, radius)
      // The thickness of the coin, seen from slightly above.
      ..drawOval(
        face(0.93).shift(Offset(0, radius * 0.14)),
        Paint()..color = FbdColors.ink,
      )
      ..drawOval(face(0.93), Paint()..color = FbdColors.ink)
      ..drawOval(face(0.79), Paint()..color = FbdColors.coinLight)
      ..drawOval(face(0.64), Paint()..color = FbdColors.tierGold);

    final star = Path();
    for (var i = 0; i < 10; i++) {
      final reach = radius * (i.isEven ? 0.54 : 0.23);
      final angle = -pi / 2 + i * pi / 5;
      final point = Offset(
        cos(angle) * reach * width,
        sin(angle) * reach - radius * 0.07,
      );
      i == 0
          ? star.moveTo(point.dx, point.dy)
          : star.lineTo(point.dx, point.dy);
    }
    canvas
      ..drawPath(star..close(), Paint()..color = FbdColors.ink)
      ..restore();
  }

  @override
  bool shouldRepaint(_CoinPainter oldDelegate) => oldDelegate.turn != turn;
}

/// The back of a card, as it lies in the deck.
class CardBack extends StatelessWidget {
  const CardBack({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _CardBackPainter(), size: Size.infinite);
}

class _CardBackPainter extends CustomPainter {
  const _CardBackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final unit = size.shortestSide;
    final field = bounds.deflate(unit * .07);
    final center = bounds.center;
    canvas
      ..drawRect(bounds, Paint()..color = FbdColors.ink)
      ..drawRect(
        bounds.deflate(unit * 0.008),
        Paint()..color = FbdColors.raised,
      )
      ..drawRect(bounds.deflate(unit * 0.035), Paint()..color = FbdColors.ink)
      ..save()
      ..clipRect(field);
    final stripe = Paint()
      ..color = FbdColors.accent
      ..strokeWidth = unit * 0.06;
    // A lit edge along each stripe, so they lie on the card as ribbons.
    final edge = Paint()
      ..color = FbdColors.raised.withValues(alpha: .3)
      ..strokeWidth = unit * .008;
    for (var x = -size.height; x < size.width; x += unit * 0.18) {
      canvas
        ..drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe)
        ..drawLine(
          Offset(x - unit * .042, size.height),
          Offset(x - unit * .042 + size.height, 0),
          edge,
        );
    }

    // The weave of the card's paper.
    final thread = Paint()
      ..color = FbdColors.raised.withValues(alpha: .07)
      ..strokeWidth = 1;
    for (var y = field.top + 1.5; y < field.bottom; y += 3) {
      canvas.drawLine(Offset(field.left, y), Offset(field.right, y), thread);
    }
    for (var x = field.left + 1.5; x < field.right; x += 3) {
      canvas.drawLine(Offset(x, field.top), Offset(x, field.bottom), thread);
    }

    // Dots that grow to the foot, then a light across, as on every print.
    final step = max(4.0, unit * .05);
    final dot = Paint()..color = FbdColors.ink.withValues(alpha: .42);
    var row = 0;
    for (var y = field.bottom; y > field.top; y -= step * .87, row++) {
      final up = (field.bottom - y) / field.height;
      for (
        var x = field.left + (row.isOdd ? step / 2 : 0);
        x < field.right + step;
        x += step
      ) {
        final r = step * .48 * (.6 * (x - field.left) / field.width + .45 - up);
        if (r > .3) canvas.drawCircle(Offset(x, y), r, dot);
      }
    }
    final light = Paint()..color = FbdColors.raised.withValues(alpha: .15);
    for (final (at, width) in [(.12, .2), (.4, .05)]) {
      final x = field.left + field.width * at, slant = field.height * .4;
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x + slant, field.top),
          Offset(x + slant + field.width * width, field.top),
          Offset(x + field.width * width, field.bottom),
          Offset(x, field.bottom),
        ], true),
        light,
      );
    }
    canvas.restore();

    // The seal: a gold ring round an engraved ball of ink with a star.
    void disc(double r, Color color) =>
        canvas.drawCircle(center, unit * r, Paint()..color = color);
    disc(.25, FbdColors.ink);
    disc(.225, FbdColors.tierGold);
    disc(.18, FbdColors.ink);
    final ring = Paint()
      ..color = FbdColors.raised.withValues(alpha: .14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * .006;
    for (final r in [.155, .13]) {
      canvas.drawCircle(center, unit * r, ring);
    }
    final star = Path();
    for (var k = 0; k < 10; k++) {
      final a = -pi / 2 + k * pi / 5;
      final at =
          center + Offset(cos(a), sin(a)) * unit * (k.isEven ? .11 : .045);
      k == 0 ? star.moveTo(at.dx, at.dy) : star.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(star..close(), Paint()..color = FbdColors.paper);
  }

  @override
  bool shouldRepaint(_CardBackPainter oldDelegate) => false;
}

/// A watch bezel round the open card. Its arrow is part of the frame and
/// points at the crest of the side that would get the card. The time left runs
/// out from beside the arrow round the card back to its other side, with one
/// notch for every second.
class TimerFrame extends CustomPainter {
  const TimerFrame({
    required this.share,
    required this.seconds,
    required this.color,
    required this.arrowAt,
  });

  static const thickness = 9.0;

  /// Share of the window that is left, 0 to 1.
  final double share;

  /// Length of the window: one notch each.
  final int seconds;
  final Color color;

  /// Place of the arrow round the frame, clockwise from the top middle.
  final double arrowAt;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = (Offset.zero & size).inflate(thickness / 2 + 1);
    final r = frame;
    final ring = Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..lineTo(r.left, r.top)
      ..close();
    final metric = ring.computeMetrics().single;
    final length = metric.length;
    // Square corners: the direction is read a little before and after the
    // point, so the arrow turns smoothly while it rounds a corner.
    Tangent at(double share) {
      Offset point(double offset) =>
          metric.getTangentForOffset(offset % length)!.position;
      final here = length * (share % 1);
      final ahead = point(here + 10) - point(here - 10);
      return Tangent(point(here), ahead / ahead.distance);
    }

    canvas
      ..drawPath(
        ring,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness + 4,
      )
      ..drawPath(
        ring,
        Paint()
          ..color = FbdColors.raised
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness,
      );
    // What is left lies just behind the arrow and ends at it.
    if (share > 0) {
      final start = arrowAt + (1 - share);
      final left = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness;
      final from = length * (start % 1), to = from + length * share;
      canvas.drawPath(metric.extractPath(from, min(to, length)), left);
      if (to > length)
        canvas.drawPath(metric.extractPath(0, to - length), left);
    }
    // Quiet notches inside the band, one for every second.
    final notch = Paint()..strokeWidth = 1.5;
    for (var i = 1; i < seconds; i++) {
      final place = i / seconds;
      final t = at(arrowAt + place);
      final normal = Offset(-t.vector.dy, t.vector.dx);
      notch.color = FbdColors.ink.withValues(
        alpha: place >= 1 - share ? .35 : .15,
      );
      canvas.drawLine(
        t.position - normal * (thickness / 2 - 1.5),
        t.position + normal * (thickness / 2 - 1.5),
        notch,
      );
    }
    // A real arrow, shaft and head, that grows out of the band.
    final t = at(arrowAt);
    final out = -Offset(-t.vector.dy, t.vector.dx);
    final side = t.vector;
    Offset p(double across, double up) => t.position + side * across + out * up;
    const shaft = 5.5, head = 15.0, neck = thickness / 2 + 11, tip = neck + 16;
    final arrow = Path()
      ..moveTo(p(-shaft, -thickness / 2).dx, p(-shaft, -thickness / 2).dy)
      ..lineTo(p(-shaft, neck).dx, p(-shaft, neck).dy)
      ..lineTo(p(-head, neck).dx, p(-head, neck).dy)
      ..lineTo(p(0, tip).dx, p(0, tip).dy)
      ..lineTo(p(head, neck).dx, p(head, neck).dy)
      ..lineTo(p(shaft, neck).dx, p(shaft, neck).dy)
      ..lineTo(p(shaft, -thickness / 2).dx, p(shaft, -thickness / 2).dy)
      ..close();
    canvas
      ..drawPath(
        arrow,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.miter,
      )
      ..drawPath(arrow, Paint()..color = color);
  }

  @override
  bool shouldRepaint(TimerFrame oldDelegate) => true;
}

/// Stamped over a sold card.
class SoldStamp extends StatelessWidget {
  const SoldStamp(this.price, {super.key});

  final int price;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    decoration: BoxDecoration(
      color: FbdColors.raised,
      border: Border.all(color: FbdColors.accent, width: 5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        if (price > 0) const Coin(size: 36),
        Text(
          price == 0 ? context.text.free : '$price',
          style: FbdText.rating.copyWith(fontSize: 52, color: FbdColors.accent),
        ),
      ],
    ),
  );
}

/// The bid buttons. Custom turns the same row into an amount picker, so the
/// table is never covered.
class BidBar extends StatefulWidget {
  const BidBar({super.key, required this.viewModel, required this.onBid});

  static const height = 56.0;

  final DraftViewModel viewModel;
  final ValueChanged<int> onBid;

  @override
  State<BidBar> createState() => _BidBarState();
}

class _BidBarState extends State<BidBar> {
  /// The card the picker was opened for; it closes by itself on the next one.
  int? _pickerCard;
  int _amount = 0;

  void _bid(int amount) {
    setState(() => _pickerCard = null);
    widget.onBid(amount);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final isPicking = _pickerCard == viewModel.cardNumber && !viewModel.isSold;
    return Row(spacing: 8, children: isPicking ? _picker() : _buttons());
  }

  List<Widget> _buttons() {
    final viewModel = widget.viewModel;
    final next = viewModel.minimumBid;
    final jump = viewModel.state.bid + 5;
    return [
      Expanded(
        child: FbdButton(
          '+1',
          onPressed: viewModel.canBid(next) ? () => _bid(next) : null,
        ),
      ),
      Expanded(
        child: FbdButton(
          '+5',
          style: FbdButtonStyle.secondary,
          onPressed: viewModel.canBid(jump) ? () => _bid(jump) : null,
        ),
      ),
      Expanded(
        child: FbdButton(
          '…',
          semanticsLabel: 'Other amount',
          style: FbdButtonStyle.tertiary,
          onPressed: viewModel.canBid(next)
              ? () => setState(() {
                  _pickerCard = viewModel.cardNumber;
                  _amount = next + 2;
                })
              : null,
        ),
      ),
    ];
  }

  List<Widget> _picker() {
    final viewModel = widget.viewModel;
    // The opponent may raise while the picker is open.
    final lowest = viewModel.minimumBid;
    final highest = viewModel.myCoins < lowest ? lowest : viewModel.myCoins;
    final amount = _amount.clamp(lowest, highest);
    return [
      _step('−', amount > lowest ? amount - 1 : null),
      Expanded(
        child: FbdButton(
          context.text.bid(amount),
          onPressed: viewModel.canBid(amount) ? () => _bid(amount) : null,
        ),
      ),
      _step('+', amount < highest ? amount + 1 : null),
      SizedBox(
        width: 56,
        child: FbdButton(
          '✕',
          semanticsLabel: context.text.close,
          style: FbdButtonStyle.tertiary,
          onPressed: () => setState(() => _pickerCard = null),
        ),
      ),
    ];
  }

  Widget _step(String label, int? amount) => SizedBox(
    width: 64,
    child: FbdButton(
      label,
      style: FbdButtonStyle.secondary,
      onPressed: amount == null ? null : () => setState(() => _amount = amount),
    ),
  );
}
