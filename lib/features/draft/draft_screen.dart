import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../core/draft/auction_state.dart';
import '../../services/draft_room.dart';
import 'draft_table.dart';
import 'draft_view_model.dart';
import 'table_layout.dart';
import 'table_surface.dart';
import 'widgets.dart';

/// S6 · the live auction, played across a table. The shared clock moves the
/// draft along; no player ever has to close or confirm anything.
class DraftScreen extends StatefulWidget {
  const DraftScreen({super.key, required this.createRoom});

  final DraftRoom Function() createRoom;

  @override
  State<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends State<DraftScreen>
    with SingleTickerProviderStateMixin {
  late final _viewModel = DraftViewModel(widget.createRoom());
  late final Ticker _ticker;
  late AuctionState _felt = _viewModel.state;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_feel);
    _ticker = createTicker((_) => setState(() {}))..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _viewModel
      ..removeListener(_feel)
      ..dispose();
    super.dispose();
  }

  /// Lets the phone vibrate with what just happened on the table.
  void _feel() {
    final before = _felt;
    final now = _felt = _viewModel.state;
    if (now.phase == AuctionPhase.finished) {
      _ticker.stop();
      setState(() {});
    } else if (now.phase == AuctionPhase.sold &&
        before.phase != AuctionPhase.sold) {
      HapticFeedback.heavyImpact();
    } else if (now.leader != null && now.bid != before.bid) {
      if (_viewModel.lastRaise >= 5) {
        HapticFeedback.heavyImpact();
      } else if (now.leader == _viewModel.me) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.lightImpact();
      }
    }
  }

  void _leave() => Navigator.pop(context);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _viewModel.isFinished,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _viewModel.room.canLeave) _leave();
    },
    child: Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: TableSurface()),
          Positioned.fill(child: TableGlow(_viewModel)),
          SafeArea(
            minimum: const EdgeInsets.only(bottom: 16),
            // The type is already large, and the whole table must be visible.
            child: MediaQuery.withNoTextScaling(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final height = constraints.maxHeight;
                  final scale = [
                    1.0,
                    height / TableLayout.minHeight,
                    constraints.maxWidth / TableLayout.minWidth,
                  ].reduce(min);
                  final size = Size(
                    constraints.maxWidth / scale,
                    height / scale,
                  );
                  return FittedBox(
                    child: SizedBox.fromSize(size: size, child: _table(size)),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _table(Size size) {
    final layout = TableLayout(size, _viewModel.me);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(rect: layout.header, child: _header()),
        if (!_viewModel.isFinished)
          Positioned.fromRect(rect: layout.status, child: _status()),
        Positioned.fromRect(
          rect: layout.bidBar,
          child: _viewModel.isFinished
              ? FbdButton('Done', onPressed: _leave)
              : BidBar(viewModel: _viewModel, onBid: _viewModel.bid),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DraftTable(viewModel: _viewModel, layout: layout),
          ),
        ),
      ],
    );
  }

  // The middle stays free for the opponent's crest.
  Widget _header() => _viewModel.isFinished
      ? const SizedBox.shrink()
      : Row(
          children: [
            if (_viewModel.room.canLeave)
              Transform.translate(
                offset: const Offset(-12, 0),
                child: FbdIconButton(
                  'close',
                  label: 'Leave',
                  onPressed: _leave,
                ),
              ),
            const Spacer(),
            Text(
              '${_viewModel.cardNumber} / ${_viewModel.cardCount}',
              semanticsLabel:
                  'Card ${_viewModel.cardNumber} of ${_viewModel.cardCount}',
              style: FbdText.titleM.copyWith(color: FbdColors.ink),
            ),
          ],
        );

  Widget _status() {
    final color = sideColor(_viewModel, _viewModel.owner);
    final bid = _viewModel.state.bid;
    // The number jumps when a bid comes in.
    final pop = 1 + 0.5 * (1 - _viewModel.timeline.coins);
    // Who leads is told by the colours; only a screen reader needs the words.
    return Semantics(
      label: _viewModel.statusText,
      child: Row(
        children: [
          if (bid > 0)
            Transform.scale(
              scale: pop,
              child: Row(
                spacing: 8,
                children: [
                  const Coin(size: 24),
                  Text('$bid', style: FbdText.titleL.copyWith(color: color)),
                ],
              ),
            ),
          const Spacer(),
          if (!_viewModel.isSold)
            Text(
              '${(_viewModel.remainingMs / 1000).ceil()}',
              style: FbdText.titleL.copyWith(
                color: _viewModel.isUrgent ? color : FbdColors.ink,
              ),
            ),
        ],
      ),
    );
  }
}
