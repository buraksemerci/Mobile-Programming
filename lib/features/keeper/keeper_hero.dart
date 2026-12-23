import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/keeper.dart';
import '../../core/models/keeper_boost.dart';
import '../../services/game_store.dart';
import '../pack/pack_view.dart';
import '../story/story_art.dart';

/// My keeper as the star of the menu: he grows out of a lit wall, with his
/// name under him and his three boosts beside him.
class KeeperHero extends StatelessWidget {
  const KeeperHero({
    super.key,
    required this.store,
    required this.height,
    this.onTap,
    this.openSlot,
    this.onSlot,
  });

  final GameStore store;
  final double height;

  /// The whole panel as a button, on the menu.
  final VoidCallback? onTap;

  /// The slot being filled, in gold, and what opens another one.
  final int? openSlot;
  final ValueChanged<int>? onSlot;

  static const _top = 26.0, _plate = 46.0;

  /// The height of a portrait for its width.
  static const _tall = 1.04;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: onTap == null ? null : context.text.tabKeeper,
    child: Pressable(
      onTap: switch (onTap) {
        null => null,
        final onTap => () {
          Haptics.select();
          onTap();
        },
      },
      builder: (context, isDown) => AnimatedSlide(
        duration: const Duration(milliseconds: 80),
        offset: Offset(0, isDown ? .012 : 0),
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, constraints) =>
                _wall(context, constraints.maxWidth),
          ),
        ),
      ),
    ),
  );

  Widget _wall(BuildContext context, double width) {
    final club = store.club!, look = store.keeper;
    final room = height - _plate - _top - 20;
    // On a small phone they stand side by side.
    final isLow = room < 60;
    final chips = width * (isLow ? .5 : .37);
    final tall = height - _plate + 6;
    final wide = (tall / _tall).clamp(0.0, width * .72);
    final left = ((width - chips - wide) / 2 + 2).clamp(-18.0, width);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          top: _top,
          child: CustomPaint(
            painter: _Wall(
              Offset(left + wide / 2, (height - _plate - _top) * .55),
            ),
          ),
        ),
        // He may reach over the wall but not under the plate.
        Positioned(
          left: -20,
          right: 0,
          top: -12,
          height: height - _plate + 12,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: left + 20,
                  bottom: -8,
                  child: Halo(
                    color: FbdColors.ink,
                    width: 7,
                    edge: 3.5,
                    child: KeeperPortrait(
                      kit: Kit.of(club),
                      width: wide,
                      face: look?.face,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: _top + 10,
          width: chips,
          height: room,
          child: Flex(
            direction: isLow ? Axis.horizontal : Axis.vertical,
            spacing: 6,
            children: [
              for (final (i, id) in store.boostIds.indexed)
                Expanded(child: _slot(context, i, KeeperBoost.byId(id))),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _plate,
          child: Slab(
            color: FbdColors.raised,
            lip: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(82, 0, 14, 0),
              child: Row(
                spacing: 10,
                children: [
                  Text(
                    'GK',
                    style: FbdText.titleM.copyWith(
                      fontSize: 18,
                      color: FbdColors.accent,
                    ),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        nameUpperCase(look?.name ?? Keeper.name),
                        style: FbdText.titleM.copyWith(color: FbdColors.ink),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Positioned(
          left: 12,
          bottom: 2,
          child: OutlinedNumber('${Keeper.overall}', size: 58, outline: 11),
        ),
        if (onSlot == null && keeperBoosts.any(store.canUpgrade))
          const Positioned(right: -8, top: _top - 14, child: NewBadge()),
      ],
    );
  }

  Widget _slot(BuildContext context, int index, KeeperBoost boost) {
    final isOpen = index == openSlot;
    final tile = Slab(
      color: isOpen
          ? FbdColors.tierGold
          : Color.lerp(FbdColors.ink, FbdColors.glowMine, .34)!,
      lip: 4,
      child: LayoutBuilder(
        builder: (context, constraints) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          // A new boost drops into the slot it was chosen for.
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, shown) => ScaleTransition(
              scale: CurvedAnimation(parent: shown, curve: Curves.easeOutBack),
              child: child,
            ),
            child: Center(
              key: ValueKey('in-${boost.id}'),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        if (onSlot != null) SlotNumber(index, isOpen: isOpen),
                        BoostEffect(
                          boost,
                          level: store.level(boost),
                          color: isOpen ? FbdColors.ink : FbdColors.coinLight,
                          size: 19,
                          hasTactic: false,
                        ),
                      ],
                    ),
                    if (constraints.maxHeight > 40 && constraints.maxWidth > 80)
                      Text(
                        context.text.boost(boost.id, boost.name.toUpperCase()),
                        style: FbdText.titleM.copyWith(
                          fontSize: 14,
                          color: isOpen ? FbdColors.ink : FbdColors.paper,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final onSlotTap = onSlot;
    if (onSlotTap == null) return tile;
    return Semantics(
      key: ValueKey('slot-$index'),
      button: true,
      selected: isOpen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.select();
          onSlotTap(index);
        },
        child: tile,
      ),
    );
  }
}

/// The number of a slot, on the slot and on the boost that is in it.
class SlotNumber extends StatelessWidget {
  const SlotNumber(this.index, {super.key, required this.isOpen});

  final int index;
  final bool isOpen;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: isOpen ? FbdColors.ink : FbdColors.paper,
    ),
    child: Text(
      '${index + 1}',
      style: FbdText.titleM.copyWith(
        fontSize: 15,
        height: 1.2,
        color: isOpen ? FbdColors.coinLight : FbdColors.ink,
      ),
    ),
  );
}

/// An ink wall with a light behind the keeper.
class _Wall extends CustomPainter {
  const _Wall(this.light);

  final Offset light;

  @override
  void paint(Canvas canvas, Size size) {
    final wall = Offset.zero & size;
    canvas
      ..drawRect(wall, Paint()..color = FbdColors.ink)
      ..save()
      ..clipRect(wall);
    paintRays(
      canvas,
      size,
      light,
      FbdColors.glowMine.withValues(alpha: .22),
      14,
    );
    canvas.drawCircle(
      light,
      size.height * .5,
      Paint()..color = FbdColors.tierGold.withValues(alpha: .9),
    );
    paintHalftone(
      canvas,
      Rect.fromLTRB(0, size.height * .25, size.width, size.height),
      FbdColors.ink.withValues(alpha: .5),
      step: 9,
    );
    canvas
      ..drawRect(
        Rect.fromLTWH(0, 0, size.width, 2),
        Paint()..color = FbdColors.raised.withValues(alpha: .22),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Wall old) => old.light != light;
}
