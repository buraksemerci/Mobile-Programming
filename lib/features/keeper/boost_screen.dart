import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../core/models/keeper_boost.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';
import '../pack/guide.dart';
import '../pack/pack_view.dart';
import '../story/story_words.dart';
import 'keeper_panel.dart';

/// Choose three keeper boosts from the twenty available: open a slot, then
/// touch the boost that goes into it. The other two stay as they are.
class BoostScreen extends StatefulWidget {
  const BoostScreen({super.key, required this.store, this.lesson});

  final GameStore store;

  /// The boost to learn levels and slots with, after the first pack.
  final KeeperBoost? lesson;

  @override
  State<BoostScreen> createState() => _BoostScreenState();
}

enum _Lesson { upgrade, equip, done }

class _BoostScreenState extends State<BoostScreen> {
  final _stage = GlobalKey<StageState>();
  final _tileKey = GlobalKey(), _doneKey = GlobalKey();
  var _openSlot = 0;
  _Lesson? _lesson;

  @override
  void initState() {
    super.initState();
    if (widget.lesson case final boost?) {
      _teach(
        widget.store.canUpgrade(boost) ? _Lesson.upgrade : _Lesson.equip,
        Stage.duration,
      );
    }
  }

  /// Lights the next thing once what the last one did has been seen.
  Future<void> _teach(_Lesson lesson, Duration wait) async {
    setState(() => _lesson = null);
    await Future<void>.delayed(wait + const Duration(milliseconds: 160));
    if (mounted) setState(() => _lesson = lesson);
  }

  void _tap(KeeperBoost boost, List<String> equipped) {
    if (widget.store.canUpgrade(boost)) {
      Haptics.heavy();
      if (_lesson == _Lesson.upgrade) {
        _teach(_Lesson.equip, const Duration(milliseconds: 700));
      }
      widget.store.upgrade(boost);
      return;
    }
    Haptics.select();
    if (_lesson == _Lesson.equip) {
      _teach(_Lesson.done, const Duration(milliseconds: 400));
    }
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
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: _screen(context)),
      if (_lesson case final lesson?)
        Positioned.fill(
          key: ValueKey(lesson),
          child: Guide(
            target: lesson == _Lesson.done ? _doneKey : _tileKey,
            text: switch (lesson) {
              _Lesson.upgrade => StoryWords.of(context).upgrade,
              _Lesson.equip => StoryWords.of(context).equip,
              _Lesson.done => StoryWords.of(context).ready,
            },
          ),
        ),
    ],
  );

  Widget _screen(BuildContext context) => PaperScaffold(
    stageKey: _stage,
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) {
            final equipped = widget.store.boostIds;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  StageSlide(
                    from: AxisDirection.up,
                    child: KeeperPanel(
                      club: widget.store.club!,
                      boostIds: equipped,
                      look: widget.store.keeper,
                      levels: widget.store.boostLevels,
                      openSlot: _openSlot,
                      onSlot: (slot) => setState(() => _openSlot = slot),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: StageSlide(
                      from: AxisDirection.right,
                      delay: .1,
                      child: GridView.builder(
                        padding: const EdgeInsets.only(bottom: 12),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisExtent: 76,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                        itemCount: keeperBoosts.length,
                        itemBuilder: (context, index) => SizedBox(
                          key: keeperBoosts[index] == widget.lesson
                              ? _tileKey
                              : null,
                          child: _tile(context, keeperBoosts[index], equipped),
                        ),
                      ),
                    ),
                  ),
                  StageSlide(
                    from: AxisDirection.down,
                    delay: .2,
                    child: FbdButton(
                      key: _doneKey,
                      context.text.boostsDone,
                      onPressed: () {
                        setState(() => _lesson = null);
                        _stage.currentState?.close();
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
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
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              color: fill,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      text.boost(boost.id, boost.name.toUpperCase()),
                      style: isEquipped && !canUpgrade && !isOpen
                          ? outlined(titleStyle, width: 4)
                          : titleStyle,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: isUnlocked
                        ? _effect(context, boost, foreground)
                        : _requirement(text, boost),
                  ),
                ],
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
