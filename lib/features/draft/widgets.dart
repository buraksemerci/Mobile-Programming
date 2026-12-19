import 'dart:math';

import 'package:flutter/material.dart';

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
    canvas
      ..drawRect(bounds, Paint()..color = FbdColors.ink)
      ..drawRect(
        bounds.deflate(unit * 0.008),
        Paint()..color = FbdColors.raised,
      )
      ..drawRect(bounds.deflate(unit * 0.035), Paint()..color = FbdColors.ink)
      ..save()
      ..clipRect(bounds.deflate(unit * 0.07));
    final stripe = Paint()
      ..color = FbdColors.accent
      ..strokeWidth = unit * 0.06;
    for (var x = -size.height; x < size.width; x += unit * 0.18) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripe,
      );
    }
    canvas
      ..restore()
      ..drawCircle(bounds.center, unit * 0.22, Paint()..color = FbdColors.paper)
      ..drawCircle(bounds.center, unit * 0.17, Paint()..color = FbdColors.ink);
  }

  @override
  bool shouldRepaint(_CardBackPainter oldDelegate) => false;
}

/// The countdown as a frame around the card. It runs out clockwise from the
/// top and has the colour of the side that would get the card.
class TimerFrame extends CustomPainter {
  const TimerFrame({
    required this.share,
    required this.color,
    required this.glow,
  });

  static const thickness = 7.0;

  final double share;
  final Color color;

  /// 0 to 1, the strength of the pulse.
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = (Offset.zero & size).inflate(thickness / 2);
    canvas.drawRect(
      frame,
      Paint()
        ..color = color.withValues(alpha: 0.2 + 0.5 * glow)
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness + 10 * glow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + 10 * glow),
    );
    canvas.drawRect(
      frame,
      Paint()
        ..color = FbdColors.raised
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness,
    );
    if (share <= 0) return;
    final path = Path()
      ..moveTo(frame.center.dx, frame.top)
      ..lineTo(frame.left, frame.top)
      ..lineTo(frame.left, frame.bottom)
      ..lineTo(frame.right, frame.bottom)
      ..lineTo(frame.right, frame.top)
      ..close();
    final metric = path.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * share),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.square
        ..strokeWidth = thickness,
    );
  }

  @override
  bool shouldRepaint(TimerFrame oldDelegate) =>
      oldDelegate.share != share ||
      oldDelegate.color != color ||
      oldDelegate.glow != glow;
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
          price == 0 ? 'FREE' : '$price',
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
          'Bid $amount',
          onPressed: viewModel.canBid(amount) ? () => _bid(amount) : null,
        ),
      ),
      _step('+', amount < highest ? amount + 1 : null),
      SizedBox(
        width: 56,
        child: FbdButton(
          '✕',
          semanticsLabel: 'Close',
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
