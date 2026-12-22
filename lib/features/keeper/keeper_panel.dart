import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/keeper_boost.dart';

/// The goalkeeper card beside the three equipped boost slots.
class KeeperPanel extends StatelessWidget {
  const KeeperPanel({
    super.key,
    required this.club,
    required this.boostIds,
    this.openSlot,
    this.onSlot,
  });

  final Club club;
  final List<String> boostIds;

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
                      child: KeeperPortrait(kit: Kit.of(club), width: 120),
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
                      nameUpperCase(Keeper.name),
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
    final tile = AnimatedContainer(
      key: ValueKey('slot-$index'),
      duration: const Duration(milliseconds: 160),
      height: 48,
      color: isOpen ? FbdColors.tierGold : FbdColors.ink,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          text.boost(id, KeeperBoost.byId(id).name.toUpperCase()),
          style: outlined(
            FbdText.titleM.copyWith(fontSize: 15, color: FbdColors.paper),
            width: 4,
          ),
        ),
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
