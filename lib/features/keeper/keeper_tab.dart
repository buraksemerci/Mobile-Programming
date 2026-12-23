import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/card_finish.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/pages.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';
import '../pack/pack_view.dart';
import '../story/story_words.dart';
import 'keeper_hero.dart';

/// T1 · the keeper and the twenty boosts: open a slot, then touch the boost
/// that goes into it. The other two stay as they are.
class KeeperTab extends StatefulWidget {
  const KeeperTab({
    super.key,
    required this.store,
    this.lesson,
    this.lessonKey,
    this.onUpgraded,
    this.onChosen,
  });

  final GameStore store;

  /// The boost to learn levels and slots with, after the first pack.
  final KeeperBoost? lesson;

  /// Where that boost lies.
  final GlobalKey? lessonKey;

  /// Told as a boost rises a level and as one is touched for a slot.
  final VoidCallback? onUpgraded, onChosen;

  @override
  State<KeeperTab> createState() => _KeeperTabState();
}

class _KeeperTabState extends State<KeeperTab> {
  static const _tileHeight = 76.0, _spacing = 8.0, _rows = 5;

  var _openSlot = 0;

  /// The page with something to do comes first.
  late final _firstTile = max(
    0,
    keeperBoosts.indexWhere(
      (boost) => widget.lesson == null
          ? widget.store.canUpgrade(boost)
          : boost == widget.lesson,
    ),
  );

  void _tap(KeeperBoost boost, List<String> equipped) {
    if (widget.store.canUpgrade(boost)) {
      Haptics.heavy();
      widget.store.upgrade(boost);
      widget.onUpgraded?.call();
      return;
    }
    Haptics.select();
    widget.onChosen?.call();
    final slot = equipped.indexOf(boost.id);
    if (slot >= 0) {
      setState(() => _openSlot = slot);
      return;
    }
    // It goes into the slot that is open, which stays open.
    equipped[_openSlot] = boost.id;
    widget.store.saveBoosts(equipped);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const top = 6.0, gap = 14.0, bottom = 10.0;
      const grid = _rows * (_tileHeight + _spacing) - _spacing + FbdPages.dots;
      // What the pages leave is for the keeper.
      final hero = (constraints.maxHeight - top - gap - bottom - grid).clamp(
        172.0,
        270.0,
      );
      final equipped = widget.store.boostIds;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, top, 20, bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StageSlide(
              from: AxisDirection.up,
              child: KeeperHero(
                store: widget.store,
                height: hero,
                openSlot: _openSlot,
                onSlot: (slot) => setState(() => _openSlot = slot),
              ),
            ),
            const SizedBox(height: gap),
            Expanded(
              child: StageSlide(
                from: AxisDirection.right,
                delay: .1,
                child: FbdPages(
                  itemCount: keeperBoosts.length,
                  itemHeight: _tileHeight,
                  columns: 2,
                  spacing: _spacing,
                  maxRows: _rows,
                  initialItem: _firstTile,
                  itemBuilder: (context, index) => SizedBox(
                    key: keeperBoosts[index] == widget.lesson
                        ? widget.lessonKey
                        : null,
                    child: _tile(context, keeperBoosts[index], equipped),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _tile(BuildContext context, KeeperBoost boost, List<String> equipped) {
    final text = context.text;
    final isUnlocked = widget.store.isUnlocked(boost);
    final slot = equipped.indexOf(boost.id), isEquipped = slot >= 0;
    final canUpgrade = widget.store.canUpgrade(boost);
    final fill = canUpgrade
        ? FbdColors.coinLight
        : slot == _openSlot && isEquipped
        ? FbdColors.tierGold
        : isEquipped
        ? FbdColors.ink
        : isUnlocked
        ? FbdColors.raised
        : FbdColors.disabledFill;
    final isOpen = slot == _openSlot;
    final foreground = canUpgrade || isOpen
        ? FbdColors.ink
        : isEquipped
        ? FbdColors.paper
        : isUnlocked
        ? FbdColors.ink
        : FbdColors.textSecondary;
    final titleStyle = FbdText.titleM.copyWith(fontSize: 16, color: foreground);

    return Semantics(
      key: ValueKey(boost.id),
      button: isUnlocked,
      enabled: isUnlocked,
      selected: isEquipped,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isUnlocked ? () => _tap(boost, equipped) : null,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: fill),
              duration: const Duration(milliseconds: 160),
              builder: (context, color, child) => DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: FbdColors.ink.withValues(alpha: .22),
                      offset: const Offset(2, 3),
                    ),
                  ],
                ),
                child: CustomPaint(
                  painter: CardPaper(color!, hasFrame: true),
                  child: child,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        text.boost(boost.id, boost.name.toUpperCase()),
                        style: titleStyle,
                      ),
                    ),
                    // Beside it stands the level.
                    Padding(
                      padding: EdgeInsets.only(right: isUnlocked ? 40 : 0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: isUnlocked
                            ? _effect(context, boost, foreground)
                            : _requirement(text, boost),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isUnlocked && widget.store.keeper != null)
              Positioned(
                right: 10,
                bottom: 8,
                child: _level(context, boost, foreground),
              ),
            if (canUpgrade)
              const Positioned(right: 6, top: 6, child: NewBadge(size: 26))
            else if (isEquipped)
              Positioned(
                right: 8,
                top: 6,
                child: SlotNumber(slot, isOpen: isOpen),
              ),
          ],
        ),
      ),
    );
  }

  Widget _effect(BuildContext context, KeeperBoost boost, Color color) =>
      BoostEffect(boost, level: widget.store.level(boost), color: color);

  /// The level, which jumps when it rises, and the cards for the next one.
  Widget _level(BuildContext context, KeeperBoost boost, Color color) {
    final level = widget.store.level(boost);
    final needed = widget.store.cardsNeeded(boost);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (needed != null)
          Text(
            '${widget.store.cards(boost)}/$needed',
            style: FbdText.labelM.copyWith(color: color),
          ),
        TweenAnimationBuilder(
          key: ValueKey(level),
          tween: Tween(begin: level > 1 ? 2.6 : 1.0, end: 1.0),
          duration: const Duration(milliseconds: 700),
          curve: Curves.elasticOut,
          builder: (context, scale, child) => Transform.scale(
            scale: scale,
            alignment: Alignment.bottomRight,
            child: child,
          ),
          child: Text(
            '${StoryWords.of(context).level} $level',
            style: FbdText.titleM.copyWith(
              fontSize: 16,
              color: level > 1 && color != FbdColors.ink
                  ? FbdColors.tierGold
                  : color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _requirement(AppText text, KeeperBoost boost) {
    final isWins = boost.unlockWins > 0;
    final current = isWins
        ? widget.store.count(Outcome.win)
        : widget.store.matches.length;
    final target = isWins ? boost.unlockWins : boost.unlockMatches;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        const FbdIcon('lock', size: 22, color: FbdColors.textSecondary),
        Text(
          '$current/$target',
          style: FbdText.titleM.copyWith(
            fontSize: 20,
            color: FbdColors.textSecondary,
          ),
        ),
        Text(
          isWins ? text.won : text.played,
          style: FbdText.labelM.copyWith(color: FbdColors.textSecondary),
        ),
      ],
    );
  }
}
