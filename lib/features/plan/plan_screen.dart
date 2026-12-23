import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/text.dart';
import '../../app/haptics.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/squad_card.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/keeper.dart';
import '../../core/models/club.dart';
import '../../core/models/formation.dart';
import '../../core/models/player_card.dart';
import '../../core/models/tactic.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/team_score.dart';
import '../draft/table_layout.dart';
import 'bond_layer.dart';
import 'plan_controls.dart';
import 'plan_layout.dart';
import 'plan_view_model.dart';
import 'team_panel.dart';

/// S7 · put the players in a formation and choose a tactic, before the match and
/// again at half time. When the time is up, the plan is locked as it stands.
class PlanScreen extends StatefulWidget {
  const PlanScreen({
    super.key,
    required this.viewModel,
    required this.club,
    this.keeper,
    required this.rival,
    required this.rivalSquad,
    required this.onReady,
    this.halfTime,
    this.remainingMs,
    this.onLeave,
    this.coach,
    this.enterFrom,
    this.slideIn = false,
  });

  /// Time left for the slower player once the first one is ready.
  static const hurryMs = 30000;

  final PlanViewModel viewModel;
  final Club club;

  /// My own keeper.
  final KeeperLook? keeper;
  final Club rival;
  final List<PlayerCard> rivalSquad;
  final ValueChanged<TeamPlan> onReady;

  /// My goals and the rival's at half time; null before the match.
  final (int, int)? halfTime;

  /// Time left on the shared clock; null when there is no hurry.
  final int Function()? remainingMs;

  /// Null when the player may not walk out.
  final VoidCallback? onLeave;

  /// Drawn over the pitch, for the tutorial.
  final Widget Function(PlanLayout layout)? coach;

  /// Where each card lay on the draft table, by id, for a table size. The
  /// cards fly from there to their places while the rest slides in.
  final Map<String, FanPlace> Function(Size size)? enterFrom;

  /// The cards are already in place, coming from the match: only the rest
  /// slides in.
  final bool slideIn;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> with TickerProviderStateMixin {
  /// At half time the strength runs out of the cards in front of the player.
  late final _drain = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  /// 0 to 1 while the screen comes in from the draft table.
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
    value: widget.enterFrom == null && !widget.slideIn ? 1 : 0,
  );

  /// The bench drawer at the right edge: shut before the match, opened with
  /// a slide at half time, and whenever a player is picked up.
  late final _drawer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: widget.coach != null && widget.enterFrom == null ? 1 : 0,
  );

  double get _drawerOpen => min(
    Curves.easeOutCubic.transform(_drawer.value),
    1 - Curves.easeInCubic.transform(_leave.value),
  );

  /// 0 to 1 while everything but the cards goes back to its edge once the
  /// plan is locked; the cards stay for the walk onto the pitch.
  late final _leave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  Timer? _clock;
  bool _isLocked = false;

  bool get _isEntering => _enter.value < 1;

  /// How far a part that starts at [from] and takes [length] of the entrance
  /// has come.
  double _came(
    double from,
    double length, [
    Curve curve = Curves.easeOutCubic,
  ]) => min(
    curve.transform(((_enter.value - from) / length).clamp(0.0, 1.0)),
    1 - Curves.easeInCubic.transform(_leave.value),
  );

  PlanViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    // The first frame of a new screen takes longest; the flight starts after
    // it, so it does not stutter. At half time the drawer opens next, then
    // the tired players lose their strength.
    if (_isEntering) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _enter.forward();
        if (!mounted) return;
        if (widget.halfTime == null && widget.coach == null) return;
        await _drawer.forward();
        if (mounted && widget.halfTime != null) _drain.forward();
      });
    } else if (widget.halfTime != null) {
      _drawer.value = 1;
      _drain.forward();
    }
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
    _drain.dispose();
    _enter.dispose();
    _leave.dispose();
    _drawer.dispose();
    super.dispose();
  }

  void _lock() {
    if (_isLocked) return;
    _clock?.cancel();
    Haptics.heavy();
    setState(() => _isLocked = true);
    final plan = _viewModel.plan;
    // The match is worked out once the screen is still, so the pause that
    // takes cannot be seen.
    _leave.forward().then((_) {
      if (mounted) widget.onReady(plan);
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) widget.onLeave?.call();
    },
    child: Scaffold(
      body: TableView(
        builder: (context, size) {
          _screen = TableScreen.of(context);
          return ListenableBuilder(
            listenable: Listenable.merge([
              _viewModel,
              _drain,
              _enter,
              _leave,
              _drawer,
            ]),
            builder: (context, _) => _content(
              PlanLayout(
                size,
                substitutes: _viewModel.squad.length - Formation.teamSize,
                drawer: _drawerOpen,
              ),
            ),
          );
        },
      ),
    ),
  );

  /// Moves a part in from the top edge (or the bottom) as it comes.
  Rect _fromEdge(Rect rect, double came, {required bool top}) => came == 1
      ? rect
      : rect.shift(
          Offset(
            0,
            (1 - came) *
                (top
                    ? _screen.top - rect.bottom - 24
                    : _screen.bottom - rect.top + 24),
          ),
        );

  /// The phone's screen in table coordinates: parts leave past its edges.
  Rect _screen = Rect.zero;

  /// While the cards fly in they lie on each other as in the fan.
  List<(int, PlayerCard)> _inPaintOrder(Map<String, FanPlace>? from) {
    final cards = _viewModel.squad.indexed.toList();
    if (_isEntering && from != null) {
      cards.sort(
        (a, b) =>
            (from[a.$2.id]?.angle ?? 0).compareTo(from[b.$2.id]?.angle ?? 0),
      );
    }
    return cards;
  }

  Widget _content(PlanLayout layout) {
    final from = widget.enterFrom?.call(layout.size);
    final top = _came(0, .6), bottom = _came(.25, .6);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: _fromEdge(layout.header, top, top: true),
          child: _header(),
        ),
        Positioned.fromRect(
          rect: _fromEdge(layout.team, _came(.08, .6), top: true),
          child: TeamPanel(_viewModel.score, kit: Kit.of(widget.club)),
        ),
        Positioned.fill(
          child: BondLayer(
            target: TeamPanel.chemistryIn(layout.team),
            lines: [
              if (!_isEntering && !_isLocked)
                for (final (:a, :b, type: _) in _viewModel.bonds)
                  (
                    key: {
                      _viewModel.squad[a].id,
                      _viewModel.squad[b].id,
                    }.join(),
                    from: layout.slot(_viewModel.formation, a).center,
                    to: layout.slot(_viewModel.formation, b).center,
                  ),
            ],
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                _keeper(layout),
                // While a player is picked up only the players stay lit.
                Positioned(
                  left: -600,
                  top: -600,
                  right: -600,
                  bottom: -600,
                  child: _shade(),
                ),
                Positioned.fromRect(
                  rect: layout.bench,
                  child: const InkBar(color: FbdColors.textSecondary),
                ),
                Positioned.fromRect(
                  rect: layout.handle.shift(
                    Offset((1 - _came(.15, .6)) * 60, 0),
                  ),
                  child: _handle(),
                ),
                for (final (slot, card) in _inPaintOrder(from))
                  _player(layout, slot, card, from: from?[card.id]),
              ],
            ),
          ),
        ),
        Positioned.fromRect(
          rect: _fromEdge(layout.formations, bottom, top: false),
          child: _shaded(_formations()),
        ),
        Positioned.fromRect(
          rect: _fromEdge(layout.tactics, _came(.3, .6), top: false),
          child: _shaded(_tactics()),
        ),
        Positioned.fromRect(
          rect: _fromEdge(layout.ready, _came(.35, .6), top: false),
          child: _shaded(
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (widget.halfTime != null)
                  Expanded(
                    flex: 2,
                    child: AllOutSwitch(
                      label: context.text.allOut,
                      isOn: _viewModel.isAllOut,
                      onTap: _isLocked
                          ? null
                          : () => _viewModel.isAllOut = !_viewModel.isAllOut,
                    ),
                  ),
                Expanded(
                  flex: 3,
                  child: ReadyButton(
                    label: context.text.ready,
                    isCompact: widget.halfTime != null,
                    onPressed: _isLocked ? null : _lock,
                  ),
                ),
              ],
            ),
          ),
        ),
        // It points at things once they stand still.
        if (widget.coach case final coach?
            when !_isEntering && !_isLocked && !_drawer.isAnimating)
          Positioned.fill(child: coach(layout)),
      ],
    );
  }

  bool get _isPicked => _viewModel.selected != null;

  /// The dark layer over everything but the players; a tap on it puts the
  /// player down again.
  Widget _shade() => IgnorePointer(
    ignoring: !_isPicked,
    child: GestureDetector(
      onTap: _viewModel.putDown,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _isPicked ? 1 : 0),
        duration: const Duration(milliseconds: 160),
        builder: (context, dark, _) =>
            ColoredBox(color: FbdColors.ink.withValues(alpha: .55 * dark)),
      ),
    ),
  );

  /// [child], with the same dark layer as the pitch while a player is picked
  /// up.
  Widget _shaded(Widget child) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [child, _shade()],
  );

  /// The tab on the drawer: an arrow that points the way it will move.
  Widget _handle() => GestureDetector(
    onTap: _isLocked
        ? null
        : () {
            Haptics.select();
            _drawer.value > .5 ? _drawer.reverse() : _drawer.forward();
          },
    child: Container(
      color: FbdColors.textSecondary,
      alignment: Alignment.center,
      child: Transform.rotate(
        angle: pi * _drawer.value,
        child: const CustomPaint(size: Size(10, 16), painter: _Chevron()),
      ),
    ),
  );

  Widget _header() {
    final left = widget.remainingMs?.call();
    // Nobody is hurried before one of the two is ready.
    final seconds = left == null || left > PlanScreen.hurryMs
        ? null
        : (max(0, left) / 1000).ceil();
    return Row(
      children: [
        // Room for the way out of a match against the bot.
        if (widget.onLeave != null) const SizedBox(width: 38),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              // The match board, smaller: the score at half time, before the
              // match the rival's players, whose places are still unknown.
              final scale = box.maxHeight / ScoreBoard.height;
              return FittedBox(
                child: SizedBox(
                  width: box.maxWidth / scale,
                  height: ScoreBoard.height,
                  child: ScoreBoard(
                    left: widget.club,
                    right: widget.rival,
                    inside: switch (widget.halfTime) {
                      final score? => _score(score),
                      null => Row(
                        children: [
                          for (final card in widget.rivalSquad)
                            Expanded(child: _rival(card)),
                        ],
                      ),
                    },
                  ),
                ),
              );
            },
          ),
        ),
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

  Widget _score((int, int) score) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      SizedBox(
        width: 54,
        child: Center(child: OutlinedNumber('${score.$1}', size: 46)),
      ),
      Text('–', style: FbdText.titleM.copyWith(color: FbdColors.paper)),
      SizedBox(
        width: 54,
        child: Center(child: OutlinedNumber('${score.$2}', size: 46)),
      ),
    ],
  );

  Widget _rival(PlayerCard card) => Semantics(
    label: '${card.name}, ${card.position.label}, ${card.overall}',
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${card.overall}',
            style: FbdText.titleM.copyWith(
              fontSize: 24,
              height: 1.1,
              color: FbdColors.paper,
            ),
          ),
          Text(
            card.position.label,
            style: FbdText.labelS.copyWith(
              fontSize: 12,
              color: FbdColors.disabledText,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _formations() => ChoiceBar<Formation>(
    name: 'formation',
    options: Formation.values,
    value: _viewModel.formation,
    label: (formation) => formation.label,
    content: FormationShape.new,
    onChanged: _isLocked ? null : (value) => _viewModel.formation = value,
  );

  Widget _tactics() => ChoiceBar<Tactic>(
    name: 'tactic',
    options: Tactic.values,
    value: _viewModel.tactic,
    label: context.text.tactic,
    content: (tactic) => TacticBadge(
      tactic,
      name: context.text.tactic(tactic),
      fit: tacticFit(_viewModel.lineup, tactic),
      maxFit: maxTacticFit,
    ),
    onChanged: _isLocked ? null : (value) => _viewModel.tactic = value,
  );

  Widget _keeper(PlanLayout layout) => Positioned.fromRect(
    rect: _fromEdge(
      layout.keeper,
      Curves.easeOutCubic.transform(((_enter.value - .2) / .6).clamp(0.0, 1.0)),
      top: false,
    ),
    child: Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox.fromSize(
        size: SquadCard.size,
        child: KeeperSquadCard(kit: Kit.of(widget.club), look: widget.keeper),
      ),
    ),
  );

  Widget _player(
    PlanLayout layout,
    int slot,
    PlayerCard card, {
    FanPlace? from,
  }) {
    final isBench = _viewModel.isSubstitute(slot);
    // While a player is picked up, every place shows what he would lose there.
    final held = _viewModel.selected;
    final view = _PlacedCard(
      card,
      kit: Kit.of(widget.club),
      place: isBench ? null : _viewModel.formation.slots[slot].label,
      penalty: _viewModel.penalty(slot, of: held),
      isPreview: held != null,
      tired: widget.halfTime == null
          ? null
          : _viewModel.tired(slot) * Curves.easeInOut.transform(_drain.value),
      isSelected: held == slot,
      label: _isEntering || _isLocked ? _came(.55, .4) : 1,
    );
    var rect = layout.slot(_viewModel.formation, slot);
    var turn = 0.0;
    if (_isEntering && from != null) {
      // One after another, the way they lay in the fan.
      final flown = _came(.04 * slot, .6, Curves.easeInOutCubic);
      final start = Rect.fromCenter(
        center: from.center - const Offset(0, PlanLayout.labelHeight / 2),
        width: SquadCard.size.width,
        height: SquadCard.size.height + PlanLayout.labelHeight,
      );
      rect = Rect.lerp(start, rect, flown)!;
      turn = from.angle * (1 - flown);
    }
    return AnimatedPositioned.fromRect(
      key: ValueKey(card.id),
      // Cards that move with the drawer or the entrance follow it at once.
      duration: _isEntering || _drawer.isAnimating || _leave.value > 0
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      rect: rect,
      child: DragTarget<int>(
        onWillAcceptWithDetails: (details) => details.data != slot,
        onAcceptWithDetails: (details) {
          Haptics.medium();
          _viewModel.swap(details.data, slot);
        },
        builder: (context, candidates, _) => Draggable<int>(
          data: slot,
          maxSimultaneousDrags: _isLocked ? 0 : 1,
          onDragStarted: () {
            Haptics.select();
            _viewModel.pickUp(slot);
            _drawer.forward();
          },
          onDraggableCanceled: (_, _) => _viewModel.putDown(),
          // The card in the hand is a little larger, as a picked one.
          feedback: Transform.scale(
            scale: 1.1,
            child: SizedBox.fromSize(
              size: layout.slot(_viewModel.formation, slot).size,
              child: Material(
                type: MaterialType.transparency,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x55081218),
                        blurRadius: 12,
                        offset: Offset(3, 6),
                      ),
                    ],
                  ),
                  child: view,
                ),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.25, child: view),
          child: GestureDetector(
            onTap: _isLocked
                ? null
                : () {
                    Haptics.select();
                    _viewModel.tap(slot);
                    if (_viewModel.selected != null) _drawer.forward();
                  },
            child: AnimatedScale(
              duration: const Duration(milliseconds: 120),
              scale: candidates.isNotEmpty || held == slot ? 1.1 : 1,
              // Moving a card only moves its picture; it is not drawn again.
              child: RepaintBoundary(
                child: turn == 0
                    ? view
                    : Transform.rotate(angle: turn, child: view),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card on the pitch under the name of its place. A red name and the lost
/// points show that the player does not belong there; a golden one, that the
/// player who has been picked up does.
class _PlacedCard extends StatelessWidget {
  const _PlacedCard(
    this.card, {
    required this.kit,
    required this.place,
    required this.penalty,
    required this.isPreview,
    required this.tired,
    required this.isSelected,
    this.label = 1,
  });

  /// How much of the place name shows, 0 to 1.
  final double label;

  final PlayerCard card;
  final Kit kit;

  /// Null on the bench.
  final String? place;
  final int penalty;

  /// Whether [penalty] is that of a player who may come here.
  final bool isPreview;
  final double? tired;
  final bool isSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Opacity(
        opacity: label,
        child: Container(
          height: PlanLayout.labelHeight,
          width: double.infinity,
          color: place == null
              ? FbdColors.textSecondary
              : penalty > 0
              ? FbdColors.accent
              : isPreview
              ? FbdColors.tierGold
              : FbdColors.ink,
          alignment: Alignment.center,
          child: Text(
            place == null
                ? context.text.substitute
                : penalty > 0
                ? '$place −$penalty'
                : place!,
            style: FbdText.labelS.copyWith(
              color: isPreview && penalty == 0 && place != null
                  ? FbdColors.ink
                  : FbdColors.paper,
            ),
          ),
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
          child: SquadCard(card, kit: kit, tired: tired),
        ),
      ),
    ],
  );
}

/// An arrow head that points left.
class _Chevron extends CustomPainter {
  const _Chevron();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(size.width, 0)
      ..lineTo(0, size.height / 2)
      ..lineTo(size.width, size.height),
    Paint()
      ..color = FbdColors.paper
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  @override
  bool shouldRepaint(_Chevron oldDelegate) => false;
}
