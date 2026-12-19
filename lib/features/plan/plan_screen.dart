import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/squad_card.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/club.dart';
import '../../core/models/formation.dart';
import '../../core/models/player_card.dart';
import '../../core/models/tactic.dart';
import '../../core/models/team_plan.dart';
import 'plan_layout.dart';
import 'plan_view_model.dart';

/// S7 · put the six players in a formation and choose a tactic. When the time
/// is up, the plan is locked as it stands.
class PlanScreen extends StatefulWidget {
  const PlanScreen({
    super.key,
    required this.viewModel,
    required this.club,
    required this.rival,
    required this.rivalSquad,
    required this.onReady,
    this.remainingMs,
    this.onLeave,
    this.coach,
  });

  final PlanViewModel viewModel;
  final Club club;
  final Club rival;
  final List<PlayerCard> rivalSquad;
  final ValueChanged<TeamPlan> onReady;

  /// Time left on the shared clock; null when there is no hurry.
  final int Function()? remainingMs;

  /// Null when the player may not walk out.
  final VoidCallback? onLeave;

  /// Drawn over the pitch, for the tutorial.
  final Widget Function(PlanLayout layout)? coach;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  Timer? _clock;
  bool _isLocked = false;

  PlanViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    if (widget.remainingMs case final remaining?) {
      _clock = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (remaining() <= 0) {
          _lock();
        } else {
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _lock() {
    if (_isLocked) return;
    _clock?.cancel();
    HapticFeedback.heavyImpact();
    setState(() => _isLocked = true);
    widget.onReady(_viewModel.plan);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) widget.onLeave?.call();
    },
    child: Scaffold(
      body: TableView(
        builder: (context, size) => ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) => _content(PlanLayout(size)),
        ),
      ),
    ),
  );

  Widget _content(PlanLayout layout) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fromRect(rect: layout.header, child: _header()),
      Positioned.fromRect(rect: layout.formations, child: _formations()),
      _keeper(layout),
      for (final (slot, card) in _viewModel.lineup.indexed)
        _player(layout, slot, card),
      Positioned.fromRect(rect: layout.tactics, child: _tactics()),
      Positioned.fromRect(
        rect: layout.ready,
        child: FbdButton('Ready', onPressed: _isLocked ? null : _lock),
      ),
      if (widget.coach case final coach?) Positioned.fill(child: coach(layout)),
    ],
  );

  Widget _header() {
    final seconds = widget.remainingMs == null
        ? null
        : (max(0, widget.remainingMs!()) / 1000).ceil();
    return Row(
      children: [
        if (widget.onLeave case final onLeave?)
          Transform.translate(
            offset: const Offset(-12, 0),
            child: FbdIconButton('close', label: 'Leave', onPressed: onLeave),
          ),
        SizedBox(height: 44, child: ClubCrest(widget.rival, hasEdge: true)),
        const SizedBox(width: 10),
        // The opponent's players are known, where they play is not.
        for (final card in widget.rivalSquad) Expanded(child: _rival(card)),
        if (seconds != null)
          SizedBox(
            width: 56,
            child: Text(
              '$seconds',
              textAlign: TextAlign.end,
              style: FbdText.titleL.copyWith(
                color: seconds <= 10 ? FbdColors.accent : FbdColors.ink,
              ),
            ),
          ),
      ],
    );
  }

  Widget _rival(PlayerCard card) => Semantics(
    label: '${card.name}, ${card.position.label}, ${card.overall}',
    excludeSemantics: true,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${card.overall}',
          style: FbdText.titleM.copyWith(
            fontSize: 18,
            height: 1.2,
            color: FbdColors.accent,
          ),
        ),
        Text(
          card.position.label,
          style: FbdText.labelS.copyWith(color: FbdColors.ink),
        ),
      ],
    ),
  );

  Widget _formations() => Row(
    spacing: 8,
    children: [
      for (final formation in Formation.values)
        Expanded(
          child: _Choice(
            formation.label,
            isSelected: formation == _viewModel.formation,
            onTap: _isLocked ? null : () => _viewModel.formation = formation,
          ),
        ),
    ],
  );

  /// In the order in which each tactic beats the next one, round to the first.
  Widget _tactics() => Row(
    children: [
      for (final tactic in Tactic.values) ...[
        Expanded(
          child: _Choice(
            tactic.label,
            isSelected: tactic == _viewModel.tactic,
            onTap: _isLocked ? null : () => _viewModel.tactic = tactic,
          ),
        ),
        SizedBox(
          width: 18,
          child: Text(
            '›',
            textAlign: TextAlign.center,
            style: FbdText.titleM.copyWith(color: FbdColors.accent),
          ),
        ),
      ],
    ],
  );

  Widget _keeper(PlanLayout layout) => Positioned.fromRect(
    rect: layout.keeper,
    child: Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox.fromSize(
        size: SquadCard.size,
        child: KeeperSquadCard(kit: Kit.of(widget.club)),
      ),
    ),
  );

  Widget _player(PlanLayout layout, int slot, PlayerCard card) {
    final view = _PlacedCard(
      card,
      kit: Kit.of(widget.club),
      place: _viewModel.formation.slots[slot].label,
      penalty: _viewModel.penalty(slot),
      isSelected: _viewModel.selected == slot,
    );
    return AnimatedPositioned.fromRect(
      key: ValueKey(card.id),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      rect: layout.slot(_viewModel.formation, slot),
      child: DragTarget<int>(
        onWillAcceptWithDetails: (details) => details.data != slot,
        onAcceptWithDetails: (details) {
          HapticFeedback.mediumImpact();
          _viewModel.swap(details.data, slot);
        },
        builder: (context, candidates, _) => Draggable<int>(
          data: slot,
          maxSimultaneousDrags: _isLocked ? 0 : 1,
          feedback: SizedBox.fromSize(
            size: layout.slot(_viewModel.formation, slot).size,
            child: Material(type: MaterialType.transparency, child: view),
          ),
          childWhenDragging: Opacity(opacity: 0.25, child: view),
          child: GestureDetector(
            onTap: _isLocked
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    _viewModel.tap(slot);
                  },
            child: AnimatedScale(
              duration: const Duration(milliseconds: 120),
              scale: candidates.isEmpty ? 1 : 1.1,
              child: view,
            ),
          ),
        ),
      ),
    );
  }
}

/// A card on the pitch under the name of its place. A red name and the lost
/// points show that the player does not belong there.
class _PlacedCard extends StatelessWidget {
  const _PlacedCard(
    this.card, {
    required this.kit,
    required this.place,
    required this.penalty,
    required this.isSelected,
  });

  final PlayerCard card;
  final Kit kit;
  final String place;
  final int penalty;
  final bool isSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        height: PlanLayout.labelHeight,
        width: double.infinity,
        color: penalty > 0 ? FbdColors.accent : FbdColors.ink,
        alignment: Alignment.center,
        child: Text(
          penalty > 0 ? '$place −$penalty' : place,
          style: FbdText.labelS.copyWith(color: FbdColors.paper),
        ),
      ),
      Expanded(
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: isSelected
                ? Border.all(color: FbdColors.accent, width: 4)
                : null,
          ),
          child: SquadCard(card, kit: kit),
        ),
      ),
    ],
  );
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, {required this.isSelected, required this.onTap});

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: isSelected,
    child: Material(
      color: isSelected ? FbdColors.ink : FbdColors.raised,
      shape: Border.all(color: FbdColors.ink, width: 2),
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: FbdText.button.copyWith(
                  color: isSelected ? FbdColors.paper : FbdColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
