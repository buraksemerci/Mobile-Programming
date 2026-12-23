import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/pack.dart';
import '../draft/widgets.dart';
import '../story/story_art.dart';
import '../story/story_talk.dart';
import 'pack_view.dart';

/// Opens a pack: it comes up from its place, every tap may make it rarer, and
/// after the last one it tears and gives its card, which then flies to where
/// it belongs.
class PackScreen extends StatefulWidget {
  const PackScreen({
    super.key,
    required this.pack,
    required this.keeper,
    required this.club,
    required this.from,
    required this.to,
    required this.onDone,
  });

  final Pack pack;
  final KeeperLook keeper;
  final Club club;

  /// Where the pack lies and where its card goes, on the screen.
  final Rect from, to;
  final VoidCallback onDone;

  @override
  State<PackScreen> createState() => _PackScreenState();
}

class _PackScreenState extends State<PackScreen> with TickerProviderStateMixin {
  AnimationController _clock(int ms) => AnimationController(
    vsync: this,
    duration: Duration(milliseconds: ms),
  );

  late final _come = _clock(560), _hit = _clock(520), _open = _clock(1700);
  late final _stamp = _clock(260), _leave = _clock(620);
  late final _idle = _clock(1500)..repeat();
  var _taps = 0;

  Pack get _pack => widget.pack;

  @override
  void initState() {
    super.initState();
    _hit.value = 1;
    Haptics.medium();
    _come.forward();
  }

  @override
  void dispose() {
    for (final clock in [_come, _hit, _open, _stamp, _leave, _idle]) {
      clock.dispose();
    }
    super.dispose();
  }

  void _tap() {
    if (!_come.isCompleted) return;
    if (_taps < _pack.rises.length) {
      // Every tap is seen, however quick they come.
      if (_hit.value < .5) return;
      setState(() => _taps++);
      Sounds.play(Sound.kick, volume: .5 + .15 * _taps);
      _pack.rises[_taps - 1] ? Haptics.heavy() : Haptics.light();
      _hit.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted && _taps == _pack.rises.length && _hit.isCompleted) _tear();
      });
    } else if (_open.isCompleted && _leave.isDismissed) {
      unawaited(_takeCard());
    }
  }

  Future<void> _tear() async {
    if (!_open.isDismissed) return;
    for (final ms in [0, 130, 260]) {
      unawaited(
        Future<void>.delayed(
          Duration(milliseconds: ms),
          () => mounted ? Haptics.light() : null,
        ),
      );
    }
    Sounds.play(Sound.pack);
    await _open.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    Haptics.heavy();
    if (_pack.isFirst) unawaited(_stamp.forward());
  }

  Future<void> _takeCard() async {
    Haptics.medium();
    await _leave.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    Haptics.heavy();
    widget.onDone();
  }

  static double _part(double value, double from, double to, [Curve? curve]) =>
      (curve ?? Curves.linear).transform(
        ((value - from) / (to - from)).clamp(0.0, 1.0),
      );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: MediaQuery.withNoTextScaling(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: Listenable.merge([
                _come,
                _hit,
                _open,
                _stamp,
                _leave,
                _idle,
              ]),
              builder: (context, _) => _scene(context, box.biggest),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _scene(BuildContext context, Size size) {
    final w = size.width, h = size.height;
    final rarity = _pack.after(_taps);
    final before = _pack.after(max(0, _taps - 1));
    final hit = _hit.value, open = _open.value;
    final color = Color.lerp(
      rarityColor(before),
      rarityColor(rarity),
      _part(hit, .1, .35),
    )!;
    final come = Curves.easeInOutCubic.transform(_come.value);
    final leave = Curves.easeInOutCubic.transform(_leave.value);
    final center = Offset(w / 2, h * .47);
    final isRise = _taps > 0 && _pack.rises[_taps - 1];

    // The pack: in from its place, hit by the taps, swelling before it tears.
    final width = min(w * .56, h * .32);
    final pack = Rect.lerp(
      widget.from,
      Rect.fromCenter(
        center: center,
        width: width,
        height: width / PackView.aspectRatio,
      ),
      come,
    )!;
    final breath = sin(_idle.value * 2 * pi) * .015 * come;
    final jump = hit < 1 ? sin(pi * hit) * .2 * (1 - hit * .4) : 0.0;
    final swell = _part(open, 0, .2, Curves.easeIn) * .12;
    final tremble = open > 0 && open < .2 ? sin(open * 260) * .03 : 0.0;
    final shake = (hit < 1 ? sin(hit * 24) * (1 - hit) * .11 : 0.0) + tremble;
    final torn = _part(open, .2, .5, Curves.easeOutCubic);
    final fall = _part(open, .42, .72, Curves.easeInCubic);
    Widget foil(PackPart part) => PackView(color: color, part: part);

    // The card: out of the pack, then up to the reader, turning over.
    final cardScale = min(w * .7, h * .4) / BoostCard.size.width;
    final out = _part(open, .24, .5, Curves.easeOutCubic);
    final near = _part(open, .48, .86, Curves.easeOutBack);
    final turn = _part(open, .5, .88, Curves.easeInOutCubic);
    final small = width * .8 / BoostCard.size.width;
    final goal = widget.to.shortestSide * .5 / BoostCard.size.width;
    final scale =
        (small + (cardScale - small) * near) * (1 - leave) + goal * leave;
    final at = Offset.lerp(
      Offset(center.dx, center.dy - out * width * .55 * (1 - near)),
      widget.to.center,
      leave,
    )!;
    final isBack = turn < .5;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: (come * (1 - leave)).clamp(0.0, 1.0),
            child: CustomPaint(
              painter: PanelBack(
                Color.lerp(color, FbdColors.ink, .72)!,
                Color.lerp(color, FbdColors.ink, .45)!,
                hasRays: true,
              ),
            ),
          ),
        ),
        if (hit < 1 && isRise)
          Positioned.fill(
            child: CustomPaint(painter: PackBurst(center, hit, width)),
          ),
        if (open > .18 && open < .75)
          Positioned.fill(
            child: CustomPaint(
              painter: PackBurst(center, _part(open, .18, .75), width * 1.3),
            ),
          ),
        if (open > .2)
          Positioned(
            left: at.dx - BoostCard.size.width / 2,
            top: at.dy - BoostCard.size.height / 2,
            child: Opacity(
              opacity: 1 - _part(_leave.value, .8, 1),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .001)
                  ..rotateY((isBack ? turn : turn - 1) * pi)
                  ..rotateZ(.04 * near + leave * .5)
                  ..multiply(Matrix4.diagonal3Values(scale, scale, 1)),
                child: isBack
                    ? SizedBox.fromSize(
                        size: BoostCard.size,
                        child: const CardBack(),
                      )
                    : BoostCard(
                        pack: _pack,
                        keeper: widget.keeper,
                        club: widget.club,
                        stamp: _stamp.value,
                      ),
              ),
            ),
          ),
        if (fall < 1)
          Positioned.fromRect(
            rect: pack.shift(Offset(0, fall * h * .8)),
            child: Transform.rotate(
              angle: shake + fall * .25,
              child: Transform.scale(
                scale: 1 + breath + jump + swell,
                child: open < .2
                    ? foil(PackPart.whole)
                    : Stack(
                        clipBehavior: Clip.none,
                        fit: StackFit.expand,
                        children: [
                          foil(PackPart.body),
                          Transform.translate(
                            offset: Offset(torn * w * .5, -torn * h * .55),
                            child: Transform.rotate(
                              angle: torn * 2.2,
                              child: foil(PackPart.top),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        if (_taps > 0 && leave == 0 && open < .45)
          Positioned(
            left: 0,
            right: 0,
            top: h * .13,
            child: Center(
              child: Transform.scale(
                scale:
                    (isRise ? Curves.elasticOut.transform(hit) : 1.0) *
                    (1 - _part(open, .25, .45)),
                child: Noise(
                  rarityName(context, rarity),
                  size: 60,
                  angle: -.07,
                ),
              ),
            ),
          ),
        if (open == 0)
          Positioned(
            left: 0,
            right: 0,
            top: h * .77,
            child: Opacity(
              opacity: come,
              child: Column(
                spacing: 16,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 14,
                    children: [
                      for (var i = 0; i < _pack.rises.length; i++)
                        _light(isLeft: i >= _taps),
                    ],
                  ),
                  if (_taps == 0) _hint(context),
                ],
              ),
            ),
          ),
        if (_open.isCompleted && _leave.value == 0)
          Positioned(
            left: 0,
            right: 0,
            top: h * .84,
            child: Center(child: _hint(context)),
          ),
      ],
    );
  }

  Widget _hint(BuildContext context) => Opacity(
    opacity: .55 + .45 * sin(_idle.value * 2 * pi),
    child: Text(
      nameUpperCase(context.text.tap),
      style: FbdText.titleM.copyWith(color: FbdColors.paper),
    ),
  );

  /// A tap that is left, or used up.
  Widget _light({required bool isLeft}) => AnimatedScale(
    scale: isLeft ? 1 : .6,
    duration: const Duration(milliseconds: 200),
    child: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isLeft ? FbdColors.coinLight : FbdColors.ink,
        border: Border.all(color: FbdColors.paper, width: 3),
      ),
    ),
  );
}
