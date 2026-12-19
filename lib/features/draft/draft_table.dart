import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/player_card_view.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/squad_card.dart';
import '../../core/draft/auction_state.dart';
import '../../core/models/club.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import 'draft_timeline.dart';
import 'draft_view_model.dart';
import 'table_layout.dart';
import 'widgets.dart';

/// Strength of the pulse that shows who would get the card, 0 to 1. Beats
/// faster in the last two seconds.
double ownerPulse(DraftViewModel viewModel, {required bool isStill}) {
  if (viewModel.isFinished) return 0;
  if (isStill || viewModel.isSold) return 1;
  final period = viewModel.isUrgent ? 400 : 1200;
  final phase = viewModel.room.now() % period / period;
  return 0.5 - 0.5 * cos(2 * pi * phase);
}

Color sideColor(DraftViewModel viewModel, Side side) =>
    side == viewModel.me ? FbdColors.ink : FbdColors.accent;

/// Tints the half of the table that belongs to the side in the lead.
class TableGlow extends StatelessWidget {
  const TableGlow(this.viewModel, {super.key});

  final DraftViewModel viewModel;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final side in Side.values)
        _half(side, isStill: MediaQuery.disableAnimationsOf(context)),
    ],
  );

  // Each half fades by itself, so the two colours never mix.
  Widget _half(Side side, {required bool isStill}) {
    final isMine = side == viewModel.me;
    // Nobody has paid yet: hint at the owner, do not shout.
    final strength = viewModel.isFinished || viewModel.owner != side
        ? 0.0
        : viewModel.state.leader == null
        ? 0.10
        : 0.26 + 0.20 * ownerPulse(viewModel, isStill: isStill);
    final color = isMine ? FbdColors.glowMine : FbdColors.accent;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: isMine ? Alignment.bottomCenter : Alignment.topCenter,
          end: isMine ? Alignment.topCenter : Alignment.bottomCenter,
          stops: const [0, 0.35, 0.6],
          colors: [
            color.withValues(alpha: strength),
            color.withValues(alpha: strength),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

/// Both squads, the deck, the open card and everything that flies between
/// them. Rebuilt every frame from [DraftViewModel.timeline].
class DraftTable extends StatefulWidget {
  const DraftTable({super.key, required this.viewModel, required this.layout});

  final DraftViewModel viewModel;
  final TableLayout layout;

  @override
  State<DraftTable> createState() => _DraftTableState();
}

class _DraftTableState extends State<DraftTable> {
  static const _flightCurve = Curves.easeInOutCubic;

  // The same widget objects every frame, so Flutter skips rebuilding them.
  final _smallCards = <(PlayerCard, Side), Widget>{};
  final _largeCards = <(PlayerCard, Side?), Widget>{};

  DraftViewModel get _viewModel => widget.viewModel;
  TableLayout get _layout => widget.layout;
  AuctionState get _state => _viewModel.state;

  Club _clubOf(Side side) => _viewModel.room.clubs[side]!;
  Kit _kitOf(Side side) => Kit.of(_clubOf(side));

  Widget _smallCard(PlayerCard card, Side side) => _smallCards.putIfAbsent(
    (card, side),
    () => RepaintBoundary(
      child: SizedBox.fromSize(
        size: SquadCard.size,
        child: SquadCard(
          card,
          kit: _kitOf(side),
          // The opponent's fan opens downwards.
          infoAtBottom: side != _viewModel.me,
        ),
      ),
    ),
  );

  /// The large card, in the kit of [side] once it is sold.
  Widget _largeCard(PlayerCard card, Side? side) => _largeCards.putIfAbsent(
    (card, side),
    () => RepaintBoundary(
      child: FittedBox(
        child: SizedBox(
          width: TableLayout.cardSize.width,
          child: PlayerCardView(
            card,
            kit: side == null ? Kit.unsigned : _kitOf(side),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final timeline = _viewModel.timeline;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final side in Side.values) ..._zone(side, timeline),
        if (_viewModel.isFinished)
          Positioned.fromRect(rect: _layout.middle, child: _result())
        else ...[
          ..._deck(timeline),
          _openCard(timeline),
          ..._flyingCoins(timeline),
        ],
        ..._dealtCards(timeline),
      ],
    );
  }

  List<Widget> _zone(Side side, DraftTimeline timeline) {
    final squad = [
      for (final (i, pick) in _state.picks.indexed)
        if (pick.side == side && timeline.flight(i) == 1) pick.card,
    ];
    final fanCount = _fanCount(side, timeline);
    // The crest of the side in the lead beats along with its half.
    final beat =
        _viewModel.owner == side && _state.leader != null && !_viewModel.isSold
        ? ownerPulse(
            _viewModel,
            isStill: MediaQuery.disableAnimationsOf(context),
          )
        : 0.0;
    return [
      Positioned.fromRect(
        rect: _layout.clubInfo(side),
        child: ClubInfo(
          club: _clubOf(side).code,
          coins: _state.coins[side]!,
          color: sideColor(_viewModel, side),
        ),
      ),
      for (final (i, card) in squad.indexed)
        _inFan(_layout.fan(side, i, fanCount), _smallCard(card, side)),
      Positioned.fromRect(
        rect: _layout.crest(side),
        child: Transform.scale(
          scale: 1 + 0.1 * beat,
          child: ClubCrest(_clubOf(side), hasEdge: true),
        ),
      ),
    ];
  }

  /// Cards in the fan of [side]. A card on its way counts in part, so the
  /// others move aside while it arrives.
  double _fanCount(Side side, DraftTimeline timeline) {
    var count = 0.0;
    for (final (i, pick) in _state.picks.indexed) {
      if (pick.side == side) {
        count += _flightCurve.transform(timeline.flight(i));
      }
    }
    return count;
  }

  Widget _inFan(FanPlace place, Widget child) => Positioned.fromRect(
    rect: Rect.fromCenter(
      center: place.center,
      width: SquadCard.size.width,
      height: SquadCard.size.height,
    ),
    child: Transform.rotate(angle: place.angle, child: child),
  );

  /// The cards still to come, face down under the open one.
  List<Widget> _deck(DraftTimeline timeline) {
    final dealt = [
      for (var i = _state.cardIndex + 1; i < _state.picks.length; i++)
        if (timeline.flight(i) > 0) i,
    ].length;
    final left = _state.pool.length - _state.cardIndex - 1 - dealt;
    return [
      for (var i = min(left, TableLayout.deckDepth); i > 0; i--)
        Positioned.fromRect(
          rect: _layout.card.shift(TableLayout.deckOffset * i.toDouble()),
          child: const CardBack(),
        ),
    ];
  }

  Widget _openCard(DraftTimeline timeline) {
    final pick = _state.currentPick;
    final flight = timeline.flight(_state.cardIndex);
    if (pick != null && flight > 0) {
      if (flight == 1) return const SizedBox.shrink();
      return _flying(
        flight,
        pick.side,
        _slotIndex(_state.cardIndex),
        from: _layout.card.shift(_layout.leanTo(pick.side)),
        start: _largeCard(pick.card, pick.side),
        end: _smallCard(pick.card, pick.side),
      );
    }

    final isStill = MediaQuery.disableAnimationsOf(context);
    final owner = _viewModel.owner;
    final angle = isStill
        ? 0.0
        : (1 - Curves.easeInOut.transform(timeline.flip)) * pi;
    final isFaceDown = angle > pi / 2;

    // The card shakes when the coins arrive, harder for a bigger raise.
    final hit = timeline.coins;
    final force = isStill || hit < 0.6 || hit == 1
        ? 0.0
        : min(_viewModel.lastRaise, 8) * 0.9 + 1.5;
    final shake = force * sin((hit - 0.6) / 0.4 * 6 * pi) * (1 - hit) * 2.5;

    return AnimatedPositioned.fromRect(
      key: ValueKey(_state.cardIndex),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      rect: _layout.card.shift(
        _state.leader == null ? Offset.zero : _layout.leanTo(owner),
      ),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..translateByDouble(shake, 0, 0, 1)
          ..rotateZ(shake * 0.003)
          ..rotateY(isFaceDown ? angle - pi : angle),
        child: isFaceDown
            ? const CardBack()
            : CustomPaint(
                painter: TimerFrame(
                  share: _viewModel.remainingShare,
                  color: sideColor(_viewModel, owner),
                  glow: _state.leader == null
                      ? 0
                      : ownerPulse(_viewModel, isStill: isStill),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  fit: StackFit.expand,
                  children: [
                    _largeCard(_state.card, pick?.side),
                    if (pick != null) _stamp(timeline, isStill: isStill),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _stamp(DraftTimeline timeline, {required bool isStill}) {
    final landed = isStill ? 1.0 : Curves.easeIn.transform(timeline.stamp);
    return Center(
      child: Opacity(
        opacity: landed,
        child: Transform.rotate(
          angle: -0.14,
          child: Transform.scale(
            scale: 2.2 - 1.2 * landed,
            child: SoldStamp(_state.bid),
          ),
        ),
      ),
    );
  }

  /// Cards dealt to the side that still has room once the other is full.
  List<Widget> _dealtCards(DraftTimeline timeline) => [
    for (final (i, pick) in _state.picks.indexed)
      if (pick.auto && timeline.flight(i) > 0 && timeline.flight(i) < 1)
        _flying(
          timeline.flight(i),
          pick.side,
          _slotIndex(i),
          from: _layout.card,
          start: const CardBack(),
          end: _smallCard(pick.card, pick.side),
        ),
  ];

  /// Which place of its squad the pick at [index] goes to.
  int _slotIndex(int index) {
    final side = _state.picks[index].side;
    return _state.picks.take(index).where((pick) => pick.side == side).length;
  }

  /// A card on its way to a squad: shrinks and turns into the small card.
  Widget _flying(
    double progress,
    Side side,
    int slot, {
    required Rect from,
    required Widget start,
    required Widget end,
  }) {
    final moved = _flightCurve.transform(progress);
    final count = _fanCount(side, _viewModel.timeline);
    final place = _layout.fan(side, slot, max(count, slot + 1.0));
    final rect = Rect.lerp(
      from,
      Rect.fromCenter(
        center: place.center,
        width: SquadCard.size.width,
        height: SquadCard.size.height,
      ),
      moved,
    )!;
    final swap = ((moved - 0.45) / 0.3).clamp(0.0, 1.0);
    return Positioned.fromRect(
      rect: rect,
      child: Transform.rotate(
        angle: place.angle * moved + sin(moved * pi) * 0.12,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (swap < 1)
              Opacity(
                opacity: 1 - swap,
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox.fromSize(
                    size: TableLayout.cardSize,
                    child: start,
                  ),
                ),
              ),
            if (swap > 0)
              Opacity(
                opacity: swap,
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox.fromSize(size: SquadCard.size, child: end),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The coins of the last bid, one after another from the club to the card.
  List<Widget> _flyingCoins(DraftTimeline timeline) {
    final leader = _state.leader;
    if (leader == null ||
        timeline.coins == 1 ||
        MediaQuery.disableAnimationsOf(context)) {
      return const [];
    }
    final info = _layout.clubInfo(leader);
    final from = Offset(info.right - 48, info.center.dy);
    final to = _layout.card.center;
    final count = _viewModel.lastRaise.clamp(1, 8);
    return [
      for (var i = 0; i < count; i++)
        if (timeline.coins * 1.4 - i * 0.05 case final t when t > 0 && t < 1)
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center:
                  Offset.lerp(from, to, Curves.easeIn.transform(t))! +
                  Offset(sin(t * pi) * (i.isEven ? 1 : -1) * 8 * (i + 1), 0),
              width: 28,
              height: 28,
            ),
            child: Coin(size: 28, turn: t * 2 + i * 0.2),
          ),
    ];
  }

  Widget _result() {
    double average(Side side) {
      final squad = _state.squad(side);
      return squad.fold(0, (sum, card) => sum + card.overall) / squad.length;
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 12,
      children: [
        for (final side in [_viewModel.me.other, _viewModel.me])
          Text(
            average(side).toStringAsFixed(1),
            semanticsLabel:
                '${_clubOf(side).code} average '
                '${average(side).toStringAsFixed(1)}',
            style: FbdText.rating.copyWith(color: sideColor(_viewModel, side)),
          ),
      ],
    );
  }
}
