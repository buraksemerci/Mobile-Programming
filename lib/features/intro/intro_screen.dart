import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../app/theme.dart';
import '../../app/widgets/player_card_view.dart';
import '../../app/widgets/table_surface.dart';
import '../../core/models/club.dart';
import '../../core/models/player_card.dart';
import '../draft/widgets.dart';
import '../match/versus.dart';

/// The opening of the app: cards rain down, a star is turned over and bought,
/// two clubs crash into each other and the cards spell the name of the game.
///
/// The whole film plays the first time only. Later it is the splash screen:
/// the rain of cards and the name. A tap skips it.
class IntroScreen extends StatefulWidget {
  const IntroScreen({
    super.key,
    required this.star,
    required this.isShort,
    required this.onDone,
  });

  /// The card that is turned over.
  final PlayerCard star;
  final bool isShort;
  final VoidCallback onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  static const _lengthMs = 7000;

  // When each scene starts, in milliseconds.
  static const _star = 1000;
  static const _flip = 1500;
  static const _coins = 2050;
  static const _versus = 3000;
  static const _name = 4400;
  static const _nameDone = 5900;

  /// How long the cards rain before the name in the short version.
  static const _shortRain = 1150;

  static const _hits = [_flip + 400, _coins + 420, _versus + 400, _name + 900];

  late final _animation = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: widget.isShort ? _lengthMs - _cut : _lengthMs,
    ),
    animationBehavior: AnimationBehavior.preserve,
  );
  int _felt = 0;
  bool _isHeard = false;
  bool _isDone = false;

  @override
  void initState() {
    super.initState();
    _animation
      ..addListener(_feel)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animation.isAnimating || _isDone) return;
    final isStill = MediaQuery.disableAnimationsOf(context);
    _felt = isStill
        ? _hits.length
        : widget.isShort
        ? _hits.where((hit) => hit < _name).length
        : 0;
    final length = _animation.duration!.inMilliseconds;
    _animation.forward(
      from: isStill ? 1 - (_lengthMs - _nameDone) / length : 0,
    );
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  void _finish() {
    if (_isDone) return;
    _isDone = true;
    widget.onDone();
  }

  /// A thump with every impact on the screen.
  void _feel() {
    if (_felt < _hits.length && _ms >= _hits[_felt]) {
      _felt++;
      Haptics.heavy();
      if (_felt < _hits.length) Sounds.play(Sound.sold);
    }
    // The stadium swells until the name lands.
    final lands = (widget.isShort ? _shortRain : _name) + 900;
    if (!_isHeard && _elapsed >= lands - _swellMs) {
      _isHeard = true;
      Sounds.play(Sound.opening);
    }
  }

  /// From the start of the opening sound to its stamp.
  static const _swellMs = 1500;

  /// What the short version leaves out between the rain and the name.
  static const _cut = _name - _shortRain;

  /// Time since the film began.
  double get _elapsed => _animation.value * _animation.duration!.inMilliseconds;

  /// The place in the whole film.
  double get _ms =>
      widget.isShort && _elapsed >= _shortRain ? _elapsed + _cut : _elapsed;

  double _part(num start, num length) => _partOf(_ms, start, length);

  static double _partOf(double ms, num start, num length) =>
      ((ms - start) / length).clamp(0, 1).toDouble();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Football Blind Draft',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Material(
        color: FbdColors.ink,
        child: LayoutBuilder(
          builder: (context, constraints) => AnimatedBuilder(
            animation: _animation,
            builder: (context, _) => AnnotatedRegion(
              // Light status bar icons while the screen is dark.
              value: _ms < _name
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: _scene(constraints.biggest),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _scene(Size size) {
    if (_ms >= _name) return _nameScene(size);
    return [
      if (_ms < _star + 900) ..._rain(size),
      if (_ms >= _star && !widget.isShort) _starScene(size),
      if (_ms >= _versus)
        VersusScene(
          progress: _part(_versus, _name - _versus),
          mine: Club(name: '', code: 'YOU', crest: starterCrests.first),
          rival: botClubs.first,
          hasNames: false,
        ),
    ];
  }

  /// Face-down cards falling from the dark, near ones larger and faster.
  List<Widget> _rain(Size size) {
    // In the short version the pitch opens over the falling cards.
    final fade = widget.isShort ? 1.0 : 1 - _part(_star + 400, 500);
    return [
      for (var i = 0; i < 20; i++)
        if (_partOf(_elapsed, i * 40, 1500 - i * 18.0) case final fall
            when fall < 1)
          _card(
            center: Offset(
              size.width * ((i * 0.37 + 0.1) % 1.0),
              size.height * (-0.2 + 0.7 * fall + 0.7 * fall * fall),
            ),
            width: size.width * (0.22 + 0.018 * i),
            angle: i * 1.3 + fall * (i.isEven ? 2.2 : -2.6),
            child: Opacity(opacity: fade, child: const CardBack()),
          ),
    ];
  }

  Widget _starScene(Size size) {
    final rise = Curves.easeOutBack.transform(_part(_star, 500));
    final turn = Curves.easeInOut.transform(_part(_flip, 420));
    final angle = (1 - turn) * pi;
    final coins = _part(_coins, 520);
    final shake = coins > 0.6 && coins < 1
        ? sin(coins * 60) * 12 * (1 - coins) * 2.5
        : 0.0;
    final glow = _part(_flip + 200, 400);
    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(
          opacity: glow,
          child: CustomPaint(painter: _Rays(turn: _ms / 2600)),
        ),
        Center(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..translateByDouble(shake, -shake, 0, 1)
              ..scaleByDouble(rise, rise, 1, 1)
              ..rotateY(angle > pi / 2 ? angle - pi : angle),
            child: SizedBox(
              width: size.width * 0.86,
              child: AspectRatio(
                aspectRatio: 353 / 283,
                child: angle > pi / 2
                    ? const CardBack()
                    : FittedBox(
                        child: SizedBox(
                          width: 353,
                          child: PlayerCardView(widget.star),
                        ),
                      ),
              ),
            ),
          ),
        ),
        for (var i = 0; i < 14; i++)
          if (coins * 1.5 - i * 0.035 case final t when t > 0 && t < 1)
            _coin(size, i, Curves.easeIn.transform(t)),
      ],
    );
  }

  /// Coins from all around the screen into the card.
  Widget _coin(Size size, int i, double t) {
    final direction = i * 2 * pi / 14;
    final from = Offset(cos(direction), sin(direction)) * size.longestSide;
    final center = size.center(Offset.zero) + from * 0.6 * (1 - t);
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: center, width: 44, height: 44),
      child: Coin(size: 44, turn: t * 2 + i * 0.13),
    );
  }

  List<Widget> _nameScene(Size size) {
    const lines = ['FOOTBALL', 'BLIND', 'DRAFT'];
    const gap = 5.0;
    final open = Curves.easeOutCubic.transform(_part(_name, 450));
    final tile = (size.width - 40 - 7 * gap) / 8;
    final wide = min(tile * 1.45, (size.width - 40 - 4 * gap) / 5);
    final heights = [tile * 1.4, wide * 1.4, wide * 1.4];
    final total = heights.reduce((a, b) => a + b) + 2 * gap * 2;

    final tiles = <Widget>[];
    var top = (size.height - total) / 2;
    var order = 0;
    for (final (row, line) in lines.indexed) {
      final width = row == 0 ? tile : wide;
      final left =
          (size.width - line.length * width - (line.length - 1) * gap) / 2;
      for (var i = 0; i < line.length; i++) {
        final place = Rect.fromLTWH(
          left + i * (width + gap),
          top,
          width,
          heights[row],
        );
        tiles.add(_letter(size, order++, line[i], place, isRed: row == 1));
      }
      top += heights[row] + gap * 2;
    }
    return [
      if (widget.isShort && open < 1) ..._rain(size),
      // The pitch opens from the middle, where the clubs met.
      ClipRect(clipper: _Opening(open), child: const TableSurface()),
      ...tiles,
    ];
  }

  /// A card that flies in face down and turns into a letter.
  Widget _letter(
    Size size,
    int order,
    String letter,
    Rect place, {
    required bool isRed,
  }) {
    final start = _name + 60 + order * 38;
    final flight = Curves.easeOutCubic.transform(_part(start, 520));
    if (flight == 0) return const SizedBox.shrink();
    final turn = Curves.easeInOut.transform(_part(start + 380, 300));
    final angle = (1 - turn) * pi;
    final direction = order * 2.4;
    final from =
        size.center(Offset.zero) +
        Offset(cos(direction), sin(direction)) * size.longestSide * 0.7;
    return Positioned.fromRect(
      rect: Rect.lerp(
        Rect.fromCenter(
          center: from,
          width: place.width * 2.4,
          height: place.height * 2.4,
        ),
        place,
        flight,
      )!,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.002)
          ..rotateZ((1 - flight) * (order.isEven ? 3 : -3))
          ..rotateY(angle > pi / 2 ? angle - pi : angle),
        child: angle > pi / 2
            ? const CardBack()
            : Container(
                decoration: BoxDecoration(
                  color: isRed ? FbdColors.accent : FbdColors.ink,
                  border: Border.all(color: FbdColors.raised, width: 2),
                ),
                padding: const EdgeInsets.all(5),
                child: FittedBox(
                  child: Text(
                    letter,
                    style: FbdText.titleL.copyWith(color: FbdColors.paper),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _card({
    required Offset center,
    required double width,
    required double angle,
    required Widget child,
  }) => Positioned.fromRect(
    rect: Rect.fromCenter(center: center, width: width, height: width * 0.8),
    child: Transform.rotate(angle: angle, child: child),
  );
}

class _Opening extends CustomClipper<Rect> {
  const _Opening(this.open);

  final double open;

  @override
  Rect getClip(Size size) => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: size.width,
    height: size.height * open,
  );

  @override
  bool shouldReclip(_Opening oldClipper) => oldClipper.open != open;
}

/// Rays turning slowly behind the star.
class _Rays extends CustomPainter {
  const _Rays({required this.turn});

  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = size.longestSide;
    final paint = Paint()..color = FbdColors.accent;
    const rays = 14;
    for (var i = 0; i < rays; i++) {
      final angle = turn + i * 2 * pi / rays;
      const half = pi / rays / 2;
      canvas.drawPath(
        Path()
          ..moveTo(center.dx, center.dy)
          ..lineTo(
            center.dx + cos(angle - half) * reach,
            center.dy + sin(angle - half) * reach,
          )
          ..lineTo(
            center.dx + cos(angle + half) * reach,
            center.dy + sin(angle + half) * reach,
          )
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Rays oldDelegate) => oldDelegate.turn != turn;
}
