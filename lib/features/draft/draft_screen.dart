import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../app/theme.dart';
import '../../app/widgets/table_view.dart';
import '../../core/draft/auction_state.dart';
import '../../services/match_room.dart';
import 'draft_table.dart';
import 'draft_view_model.dart';
import 'table_layout.dart';
import 'widgets.dart';

/// S6 · the live auction, played across a table. The shared clock moves the
/// draft along; no player ever has to close or confirm anything.
class DraftScreen extends StatefulWidget {
  const DraftScreen({
    super.key,
    required this.room,
    required this.onFinished,
    this.onLeave,
    this.coach,
    this.hasDeck = false,
  });

  /// How long both full squads stay on the table before the plan phase.
  static const revealMs = 3000;

  final MatchRoom room;
  final VoidCallback onFinished;

  /// The way back of the phone; null when the player may not walk out.
  final VoidCallback? onLeave;

  /// Drawn over the table, for the tutorial.
  final Widget Function(TableLayout layout)? coach;

  /// The screen before has left the crests and the deck in their places; the
  /// rest slides in while the first card opens.
  final bool hasDeck;

  @override
  State<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends State<DraftScreen>
    with TickerProviderStateMixin {
  late final _viewModel = DraftViewModel(widget.room);

  /// 0 to 1 while the table is laid after the crests have met: the cards
  /// are thrown on, the words and buttons slide in from their edges.
  late final _enter = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.hasDeck ? 700 : 1100),
    // The tutorial points at the table from its first moment.
    value: widget.coach == null || widget.hasDeck ? 0 : 1,
  );
  late final Ticker _ticker;
  late AuctionState _felt = _viewModel.state;
  bool _isOver = false;

  /// When the last card was sold, on the shared clock.
  int? _finishedAt;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_feel);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _enter.forward();
    });
    _ticker = createTicker((_) {
      setState(() {});
      // Moves on by the shared clock, the same moment the table has cleared.
      final at = _finishedAt;
      if (at != null &&
          !_isOver &&
          widget.room.now() - at >= DraftScreen.revealMs) {
        _isOver = true;
        widget.onFinished();
      }
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _enter.dispose();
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
      if (_finishedAt == null) {
        _finishedAt = widget.room.now();
        Haptics.medium();
      }
    } else if (now.phase == AuctionPhase.sold &&
        before.phase != AuctionPhase.sold) {
      Haptics.heavy();
      Sounds.play(Sound.sold);
    } else if (now.cardIndex != before.cardIndex) {
      Sounds.play(Sound.card);
    } else if (now.leader != null && now.bid != before.bid) {
      Sounds.play(Sound.coin);
      if (_viewModel.lastRaise >= 5) {
        Haptics.heavy();
      } else if (now.leader == _viewModel.me) {
        Haptics.medium();
      } else {
        Haptics.light();
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) widget.onLeave?.call();
    },
    child: Scaffold(
      body: TableView(builder: (context, size) => _table(context, size)),
    ),
  );

  Widget _table(BuildContext context, Size size) {
    final layout = TableLayout(size, _viewModel.me);
    final screen = TableScreen.of(context);
    // Past the edge of the phone's screen until the table is laid.
    Rect slid(Rect rect, double from, {required bool up}) {
      final u = Curves.easeOutCubic.transform(
        ((_enter.value - from) / .5).clamp(0.0, 1.0),
      );
      if (u == 1) return rect;
      final away = up
          ? screen.top - rect.bottom - 20
          : screen.bottom - rect.top + 20;
      return rect.shift(Offset(0, away * (1 - u)));
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: slid(layout.header, .2, up: true),
          child: _header(),
        ),
        if (!_viewModel.isFinished) ...[
          Positioned.fromRect(
            rect: slid(layout.status, .35, up: false),
            child: _status(),
          ),
          Positioned.fromRect(
            rect: slid(layout.bidBar, .45, up: false),
            child: BidBar(viewModel: _viewModel, onBid: _viewModel.bid),
          ),
        ],
        Positioned.fill(
          child: IgnorePointer(
            child: DraftTable(
              viewModel: _viewModel,
              layout: layout,
              enter: _enter.value,
              hasDeck: widget.hasDeck,
              finishMs: _finishedAt == null
                  ? 0
                  : (widget.room.now() - _finishedAt!).toDouble(),
            ),
          ),
        ),
        if (widget.coach case final coach?)
          Positioned.fill(child: coach(layout)),
      ],
    );
  }

  // The middle stays free for the opponent's crest.
  Widget _header() => _viewModel.isFinished
      ? const SizedBox.shrink()
      : Row(
          children: [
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
