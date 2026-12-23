import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/pack.dart';
import '../story/story_art.dart';
import '../story/story_words.dart';

Color rarityColor(Rarity rarity) => switch (rarity) {
  Rarity.common => FbdColors.tierSilver,
  Rarity.rare => FbdColors.glowMine,
  Rarity.epic => FbdColors.accent,
  Rarity.legendary => FbdColors.tierGold,
};

String rarityName(BuildContext context, Rarity rarity) {
  final words = StoryWords.of(context);
  return switch (rarity) {
    Rarity.common => words.common,
    Rarity.rare => words.rare,
    Rarity.epic => words.epic,
    Rarity.legendary => words.legendary,
  };
}

/// Which piece of the foil to draw once it is torn.
enum PackPart { whole, top, body }

/// A pack: foil in the colour of its rarity with the keeper's glove on it.
class PackView extends StatelessWidget {
  const PackView({
    super.key,
    required this.color,
    this.part = PackPart.whole,
    this.isSilhouette = false,
  });

  /// Width by height.
  static const aspectRatio = .74;

  /// Where the foil tears, in parts of its height.
  static const tearsAt = .17;

  final Color color;
  final PackPart part;

  /// The empty place of a pack.
  final bool isSilhouette;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspectRatio,
    child: LayoutBuilder(
      builder: (context, box) => CustomPaint(
        painter: _Foil(color, part, isSilhouette: isSilhouette),
        child: part == PackPart.top || isSilhouette
            ? null
            : Align(
                alignment: const Alignment(0, .16),
                child: FbdIcon(
                  'glove',
                  size: box.maxWidth * .44,
                  color: FbdColors.paper,
                ),
              ),
      ),
    ),
  );
}

class _Foil extends CustomPainter {
  const _Foil(this.color, this.part, {required this.isSilhouette});

  final Color color;
  final PackPart part;
  final bool isSilhouette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const teeth = 9;
    final tooth = w * .035;
    final outline = Path()..moveTo(0, tooth);
    for (var i = 0; i < teeth; i++) {
      outline
        ..lineTo(w * (i + .5) / teeth, 0)
        ..lineTo(w * (i + 1) / teeth, tooth);
    }
    outline.quadraticBezierTo(w * .965, h / 2, w, h - tooth);
    for (var i = teeth; i > 0; i--) {
      outline
        ..lineTo(w * (i - .5) / teeth, h)
        ..lineTo(w * (i - 1) / teeth, h - tooth);
    }
    outline
      ..quadraticBezierTo(w * .035, h / 2, 0, tooth)
      ..close();
    if (isSilhouette) {
      canvas.drawPath(outline, Paint()..color = color);
      return;
    }
    final tear = h * PackView.tearsAt;
    canvas.save();
    if (part != PackPart.whole) {
      final edge = Path()
        ..moveTo(-w, part == PackPart.top ? -h : h * 2)
        ..lineTo(-w, tear);
      for (var i = 0; i <= 12; i++) {
        edge.lineTo(w * i / 12, tear + (i.isEven ? 1 : -1) * w * .022);
      }
      edge
        ..lineTo(w * 2, tear)
        ..lineTo(w * 2, part == PackPart.top ? -h : h * 2)
        ..close();
      canvas.clipPath(edge);
    }
    canvas
      ..save()
      ..clipPath(outline)
      ..drawPaint(Paint()..color = color)
      // The light on the foil.
      ..drawPath(
        Path()..addPolygon([
          Offset(w * .1, 0),
          Offset(w * .42, 0),
          Offset(w * .1, h),
          Offset(-w * .22, h),
        ], true),
        Paint()..color = FbdColors.raised.withValues(alpha: .32),
      );
    paintHalftone(
      canvas,
      Rect.fromLTWH(0, h * .55, w, h * .45),
      FbdColors.ink.withValues(alpha: .26),
    );
    final band = Paint()..color = FbdColors.ink;
    canvas
      ..drawRect(Rect.fromLTWH(0, h * .1, w, h * .035), band)
      ..drawRect(Rect.fromLTWH(0, h * .87, w, h * .035), band)
      ..restore()
      ..drawCircle(Offset(w / 2, h * .54), w * .345, band)
      ..drawCircle(
        Offset(w / 2, h * .54),
        w * .31,
        Paint()
          ..color = FbdColors.paper
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .018,
      )
      ..drawPath(
        outline,
        Paint()
          ..color = FbdColors.ink
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w * .035,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Foil oldDelegate) =>
      oldDelegate.color != color || oldDelegate.part != part;
}

/// The packs won so far, in their places on the menu.
class PackSlots extends StatefulWidget {
  const PackSlots({
    super.key,
    required this.packs,
    required this.keys,
    this.hidden,
    this.onOpen,
  });

  static const height = 84.0;

  final List<Pack> packs;

  /// Where a pack lies in its [slot].
  static Rect packIn(Rect slot) => Rect.fromCenter(
    center: slot.topCenter + const Offset(0, (height - 14) / 2),
    width: (height - 14) * PackView.aspectRatio,
    height: height - 14,
  );

  /// The places, for the packs that fly in and out.
  final List<GlobalKey> keys;

  /// The pack that is on its way.
  final int? hidden;
  final ValueChanged<int>? onOpen;

  @override
  State<PackSlots> createState() => _PackSlotsState();
}

class _PackSlotsState extends State<PackSlots> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(PackSlots oldWidget) {
    super.didUpdateWidget(oldWidget);
    _watch();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// The clock runs only while a pack waits.
  void _watch() {
    _tick?.cancel();
    final now = DateTime.now();
    if (!widget.packs.any((pack) => pack.isWaiting(now))) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {});
      final now = DateTime.now();
      if (!widget.packs.any((pack) => pack.isWaiting(now))) _tick?.cancel();
    });
  }

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      for (var i = 0; i < Pack.slots; i++)
        Expanded(
          child: _slot(
            context,
            i,
            i < widget.packs.length && i != widget.hidden,
          ),
        ),
    ],
  );

  Widget _slot(BuildContext context, int i, bool isFull) => Semantics(
    button: isFull,
    label: isFull ? StoryWords.of(context).open : null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isFull ? () => widget.onOpen?.call(i) : null,
      child: SizedBox(
        key: widget.keys[i],
        height: PackSlots.height,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              left: 0,
              right: 0,
              top: 14,
              bottom: 0,
              child: CustomPaint(painter: _Slot(isFull: isFull)),
            ),
            Positioned(
              top: 0,
              bottom: 14,
              child: SizedBox(
                height: PackSlots.height - 14,
                child: isFull
                    ? Halo(
                        color: FbdColors.ink,
                        width: 4,
                        edge: 2,
                        child: PackView(color: rarityColor(Rarity.common)),
                      )
                    : const Padding(
                        padding: EdgeInsets.fromLTRB(12, 27, 12, 3),
                        child: PackView(color: _Slot.shape, isSilhouette: true),
                      ),
              ),
            ),
            if (isFull)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _label(context, widget.packs[i]),
              ),
          ],
        ),
      ),
    ),
  );

  /// Red when it can be opened, else how long it takes; in gold once the
  /// clock runs.
  Widget _label(BuildContext context, Pack pack) {
    final words = StoryWords.of(context), now = DateTime.now();
    final isReady = pack.isReady(now), isWaiting = pack.isWaiting(now);
    final label = isReady
        ? words.open
        : isWaiting
        ? _clock(pack.opensAt!.difference(now))
        : '${pack.wait.inHours} ${words.hours}';
    return CustomPaint(
      painter: SlabPainter(isReady ? FbdColors.accent : FbdColors.ink, lip: 0),
      child: Container(
        height: 22,
        alignment: Alignment.center,
        child: Text(
          label,
          style: FbdText.titleM.copyWith(
            fontSize: 15,
            height: 1.2,
            color: isWaiting ? FbdColors.coinLight : FbdColors.paper,
          ),
        ),
      ),
    );
  }

  static String _clock(Duration left) {
    String two(int number) => '${number % 60}'.padLeft(2, '0');
    return '${left.inHours}:${two(left.inMinutes)}:${two(left.inSeconds)}';
  }
}

/// A place of the shelf the packs stand on: a blue block with a dark bed.
class _Slot extends CustomPainter {
  const _Slot({required this.isFull});

  static const _shelf = Color(0xFF1D4666), shape = Color(0xFF2A5B80);

  final bool isFull;

  @override
  void paint(Canvas canvas, Size size) {
    const SlabPainter(_shelf, lip: 5).paint(canvas, size);
    final bed = Rect.fromLTRB(6, 6, size.width - 6, size.height - 11);
    canvas
      ..drawRect(bed, Paint()..color = FbdColors.ink)
      ..drawRect(
        Rect.fromLTWH(bed.left, bed.bottom, bed.width, 1.5),
        Paint()..color = FbdColors.raised.withValues(alpha: .25),
      );
  }

  @override
  bool shouldRepaint(_Slot old) => old.isFull != isFull;
}

/// What a boost does, in signs and numbers.
class BoostEffect extends StatelessWidget {
  const BoostEffect(
    this.boost, {
    super.key,
    required this.level,
    required this.color,
    this.size = 20,
    this.hasTactic = true,
  });

  final KeeperBoost boost;

  /// Whether the tactic it works against is told.
  final bool hasTactic;
  final int level;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = FbdText.titleM.copyWith(fontSize: size, color: color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: size * .3,
      children: [
        if (boost.score > 0) ...[
          FbdIcon('glove', size: size * 1.1, color: color),
          Text('+${boost.keeperPointsAt(level)}', style: style),
        ],
        if (boost.penaltySave > 0) ...[
          FbdIcon('spot', size: size * 1.1, color: color),
          Text('+${(boost.penaltySaveAt(level) * 100).round()}%', style: style),
        ],
        if (boost.against case final tactic? when hasTactic)
          Text(
            nameUpperCase(context.text.tactic(tactic)),
            style: FbdText.labelM.copyWith(color: color),
          ),
      ],
    );
  }
}

/// A boost as it comes out of a pack, with my keeper on it.
class BoostCard extends StatelessWidget {
  const BoostCard({
    super.key,
    required this.pack,
    required this.keeper,
    required this.club,
    this.stamp = 1,
  });

  static const size = Size(270, 384);

  final Pack pack;
  final KeeperLook keeper;
  final Club club;

  /// 0 to 1 while the stamp of the first pack lands.
  final double stamp;

  @override
  Widget build(BuildContext context) {
    final words = StoryWords.of(context);
    final boost = KeeperBoost.byId(pack.boostId);
    final color = rarityColor(pack.rarity);
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: FbdColors.ink, width: 5),
                boxShadow: const [
                  BoxShadow(color: FbdColors.ink, offset: Offset(7, 8)),
                ],
              ),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(color: FbdColors.ink, width: 3),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: FbdColors.ink,
                      height: 34,
                      alignment: Alignment.center,
                      child: Text(
                        rarityName(context, pack.rarity),
                        style: FbdText.titleM.copyWith(
                          fontSize: 18,
                          height: 1.2,
                          letterSpacing: 4,
                          color: FbdColors.coinLight,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRect(
                        child: CustomPaint(
                          painter: PanelBack(
                            Color.lerp(color, FbdColors.raised, .45)!,
                            Color.lerp(color, FbdColors.raised, .1)!,
                            hasRays: true,
                          ),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: StoryFace(
                              keeper.face,
                              width: 196,
                              kit: Kit.of(club),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Container(
                      color: FbdColors.ink,
                      height: 58,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          context.text.boost(
                            boost.id,
                            boost.name.toUpperCase(),
                          ),
                          style: FbdText.titleL.copyWith(
                            fontSize: 34,
                            height: 1.25,
                            color: FbdColors.paper,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      color: FbdColors.raised,
                      height: 54,
                      alignment: Alignment.center,
                      child: BoostEffect(
                        boost,
                        level: 1,
                        color: FbdColors.ink,
                        size: 30,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: -20,
            top: -24,
            child: OutlinedNumber('×${pack.count}', size: 54, outline: 12),
          ),
          if (pack.isFirst && stamp > 0)
            Positioned(
              left: -14,
              bottom: 122,
              child: Opacity(
                opacity: min(1, stamp * 2),
                child: Transform.rotate(
                  angle: -.2,
                  child: Transform.scale(
                    scale: 2.4 - 1.4 * Curves.easeIn.transform(stamp),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: FbdColors.raised,
                        border: Border.all(color: FbdColors.accent, width: 4),
                      ),
                      child: Text(
                        words.firstPack,
                        style: FbdText.titleM.copyWith(
                          fontSize: 22,
                          height: 1.2,
                          color: FbdColors.accent,
                        ),
                      ),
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

/// Something new waits here.
class NewBadge extends StatefulWidget {
  const NewBadge({super.key, this.size = 34});

  final double size;

  @override
  State<NewBadge> createState() => _NewBadgeState();
}

class _NewBadgeState extends State<NewBadge> with TickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..forward();
  late final _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pop.dispose();
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ScaleTransition(
      scale: CurvedAnimation(parent: _pop, curve: Curves.easeOutBack),
      child: ScaleTransition(
        scale: Tween(begin: 1.0, end: 1.14).animate(_beat),
        child: Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: FbdColors.accent,
            border: Border.all(color: FbdColors.paper, width: 2.5),
          ),
          child: Text(
            '!',
            style: FbdText.titleM.copyWith(
              fontSize: widget.size * .62,
              height: 1.15,
              color: FbdColors.paper,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Light that breaks out from behind the pack.
class PackBurst extends CustomPainter {
  const PackBurst(this.center, this.t, this.reach);

  final Offset center;
  final double t, reach;

  @override
  void paint(Canvas canvas, Size size) {
    final out = Curves.easeOutCubic.transform(t);
    final paint = Paint()..color = FbdColors.coinLight.withValues(alpha: 1 - t);
    const rays = 14;
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * pi / rays + .2;
      final from = reach * (.5 + out * .5);
      final to = from + reach * (i.isEven ? .75 : .45) * out;
      Offset at(double angle, double r) =>
          center + Offset(cos(angle), sin(angle)) * r;
      canvas.drawPath(
        Path()
          ..addPolygon([at(a - .07, from), at(a, to), at(a + .07, from)], true),
        paint,
      );
    }
    canvas.drawCircle(
      center,
      reach * (.6 + out * .9),
      Paint()
        ..color = FbdColors.paper.withValues(alpha: (1 - t) * .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14 * (1 - t),
    );
  }

  @override
  bool shouldRepaint(PackBurst oldDelegate) => oldDelegate.t != t;
}
