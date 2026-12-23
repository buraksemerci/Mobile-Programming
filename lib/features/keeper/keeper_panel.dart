import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/keeper_boost.dart';
import '../pack/pack_view.dart';

/// The goalkeeper card beside the three equipped boost slots.
class KeeperPanel extends StatelessWidget {
  const KeeperPanel({
    super.key,
    required this.club,
    required this.boostIds,
    this.openSlot,
    this.onSlot,
    this.look,
    this.levels = const {},
  });

  final Club club;
  final List<String> boostIds;

  /// Levels above the first, by boost.
  final Map<String, int> levels;

  /// The keeper the player has made.
  final KeeperLook? look;

  /// Index of the slot being replaced, highlighted in gold.
  final int? openSlot;

  /// When set, each slot is a button that opens that slot.
  final ValueChanged<int>? onSlot;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Container(
            width: 128,
            decoration: BoxDecoration(
              border: Border.all(color: FbdColors.ink, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRect(
                  child: Container(
                    height: 80,
                    color: FbdColors.tierSilver,
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      maxHeight: double.infinity,
                      child: KeeperPortrait(
                        kit: Kit.of(club),
                        width: 120,
                        face: look?.face,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    spacing: 6,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${Keeper.overall}',
                        style: FbdText.titleL.copyWith(
                          fontSize: 28,
                          color: FbdColors.ink,
                        ),
                      ),
                      Text(
                        'GK',
                        style: FbdText.titleM.copyWith(
                          fontSize: 15,
                          color: FbdColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  color: FbdColors.ink,
                  padding: const EdgeInsets.all(8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      nameUpperCase(look?.name ?? Keeper.name),
                      style: FbdText.titleM.copyWith(
                        fontSize: 15,
                        color: FbdColors.paper,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              spacing: 6,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < boostIds.length; i++)
                  _slot(text, i, boostIds[i]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(AppText text, int index, String id) {
    final isOpen = index == openSlot;
    final boost = KeeperBoost.byId(id);
    final color = isOpen ? FbdColors.ink : FbdColors.paper;
    final name = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text.boost(id, boost.name.toUpperCase()),
        style: isOpen
            ? FbdText.titleM.copyWith(fontSize: 16, color: color)
            : outlined(
                FbdText.titleM.copyWith(fontSize: 15, color: color),
                width: 4,
              ),
      ),
    );
    final tile = AnimatedContainer(
      key: ValueKey('slot-$index'),
      duration: const Duration(milliseconds: 160),
      height: 48,
      color: isOpen ? FbdColors.tierGold : FbdColors.ink,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: onSlot == null
          ? name
          : Row(
              spacing: 8,
              children: [
                SlotNumber(index, isOpen: isOpen),
                // A new boost drops into the slot it was chosen for.
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    transitionBuilder: (child, shown) => ScaleTransition(
                      scale: CurvedAnimation(
                        parent: shown,
                        curve: Curves.easeOutBack,
                      ),
                      child: child,
                    ),
                    child: Align(
                      key: ValueKey('in-$id'),
                      alignment: Alignment.centerLeft,
                      child: name,
                    ),
                  ),
                ),
                BoostEffect(
                  boost,
                  level: levels[id] ?? 1,
                  color: color,
                  size: 16,
                  hasTactic: false,
                ),
              ],
            ),
    );
    final onTap = onSlot;
    if (onTap == null) return tile;
    return Semantics(
      button: true,
      selected: isOpen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.select();
          onTap(index);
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
