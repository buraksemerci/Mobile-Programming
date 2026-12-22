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
import 'keeper_panel.dart';

/// Choose three keeper boosts from the twenty available.
class BoostScreen extends StatefulWidget {
  const BoostScreen({super.key, required this.store});

  final GameStore store;

  @override
  State<BoostScreen> createState() => _BoostScreenState();
}

class _BoostScreenState extends State<BoostScreen> {
  final _stage = GlobalKey<StageState>();
  var _openSlot = 0;

  void _tap(KeeperBoost boost, List<String> equipped) {
    Haptics.select();
    final slot = equipped.indexOf(boost.id);
    if (slot >= 0) {
      setState(() => _openSlot = slot);
      return;
    }
    equipped[_openSlot] = boost.id;
    widget.store.saveBoosts(equipped);
    setState(() => _openSlot = (_openSlot + 1) % KeeperBoost.equippedCount);
  }

  @override
  Widget build(BuildContext context) => PaperScaffold(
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
                        itemBuilder: (context, index) =>
                            _tile(context, keeperBoosts[index], equipped),
                      ),
                    ),
                  ),
                  StageSlide(
                    from: AxisDirection.down,
                    delay: .2,
                    child: FbdButton(
                      context.text.boostsDone,
                      onPressed: () => _stage.currentState?.close(),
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
    final isEquipped = equipped.contains(boost.id);
    final fill = isEquipped
        ? FbdColors.ink
        : isUnlocked
        ? FbdColors.raised
        : FbdColors.disabledFill;
    final foreground = isEquipped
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
        child: AnimatedContainer(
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
                  style: isEquipped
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
      ),
    );
  }

  Widget _effect(BuildContext context, KeeperBoost boost, Color color) {
    final numberStyle = FbdText.titleM.copyWith(fontSize: 20, color: color);
    final isTurkish =
        Localizations.maybeLocaleOf(context)?.languageCode == 'tr';
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (boost.score > 0) ...[
          FbdIcon('glove', size: 22, color: color),
          Text('+${boost.keeperPoints}', style: numberStyle),
        ],
        if (boost.penaltySave > 0) ...[
          FbdIcon('spot', size: 22, color: color),
          Text('+${(boost.penaltySave * 100).round()}%', style: numberStyle),
        ],
        if (boost.against case final tactic?)
          Text(
            isTurkish
                ? nameUpperCase(context.text.tactic(tactic))
                : context.text.tactic(tactic).toUpperCase(),
            style: FbdText.labelM.copyWith(color: color),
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
