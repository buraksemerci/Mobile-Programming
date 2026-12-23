import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/club.dart';
import '../../core/models/side.dart';
import '../draft/table_layout.dart';
import '../draft/widgets.dart';

/// From the torn ticket to the draft table, without a cut. My crest comes up
/// to the middle while a rival is looked for, a deck shuffling behind it; the
/// rival's crest drops in from the top; then both slide to their places on
/// the table and the draft begins.
class MeetScreen extends StatefulWidget {
  const MeetScreen({
    super.key,
    required this.mine,
    required this.rival,
    required this.onDone,
    this.searchMs = 0,
    this.onCancel,
  });

  final Club mine;
  final Club rival;
  final VoidCallback onDone;

  /// How long the search lasts; 0 when the rival is already known.
  final int searchMs;

  /// Null while the search may not be given up.
  final VoidCallback? onCancel;

  /// From the rival found to the draft table.
  static const meetMs = 2200;

  @override
  State<MeetScreen> createState() => _MeetScreenState();
}

class _MeetScreenState extends State<MeetScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _ms = 0;
  bool _isDone = false, _hasLanded = false, _isCancelled = false;

  /// When the rival is found: after the search, or once my crest is up.
  double get _foundAt => max(widget.searchMs.toDouble(), 450);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      setState(() => _ms = elapsed.inMicroseconds / 1000);
      if (!_hasLanded && _ms > _foundAt + 450) {
        _hasLanded = true;
        Haptics.heavy();
      }
      if (!_isDone && _ms > _foundAt + MeetScreen.meetMs) {
        _isDone = true;
        _ticker.stop();
        widget.onDone();
      }
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double _part(double from, double length, [Curve curve = Curves.linear]) =>
      curve.transform(((_ms - from) / length).clamp(0.0, 1.0));

  void _cancel() {
    if (_isCancelled || _ms >= _foundAt) return;
    _isCancelled = true;
    widget.onCancel?.call();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: TableView(
      builder: (context, size) {
        final layout = TableLayout(size, Side.home);
        final screen = TableScreen.of(context);
        final middle = Offset(size.width / 2, size.height * .46);
        const big = Size(132, 154);
        final found = _foundAt;
        // Mine: up from below to the middle, down a little when the rival
        // lands, then to its place on the table.
        final up = _part(0, 450, Curves.easeOutCubic);
        final apart = _part(found, 450, Curves.easeOutCubic);
        final toTable = _part(found + 1350, 650, Curves.easeInOutCubic);
        final mineAt = Offset.lerp(
          Offset.lerp(
            Offset(middle.dx, screen.bottom + big.height),
            middle,
            up,
          )!,
          middle + const Offset(0, 120),
          apart,
        )!;
        final rivalDrop = _part(found, 450, Curves.easeOutBack);
        final rivalAt = Offset.lerp(
          Offset(middle.dx, screen.top - big.height),
          middle - const Offset(0, 120),
          rivalDrop,
        )!;
        Rect place(Offset at, Rect table) => Rect.lerp(
          Rect.fromCenter(center: at, width: big.width, height: big.height),
          table,
          toTable,
        )!;
        final shake = _hasLanded
            ? sin((_ms - found - 450) / 1000 * 50) *
                  6 *
                  exp(-(_ms - found - 450) / 1000 * 7)
            : 0.0;
        final searching = _ms < found;
        final searchAway = 1 - _part(found - 100, 300);
        final versus =
            _part(found + 450, 300, Curves.easeOutBack) *
            (1 - _part(found + 1350, 250));
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (searchAway > 0) ...[
              // A deck being shuffled behind my crest.
              for (var k = 0; k < 3; k++)
                Positioned.fromRect(
                  rect: Rect.fromCenter(
                    center:
                        mineAt +
                        Offset(
                          sin(_ms / 260 + k * 2.1) * 78 * up,
                          -10.0 + k * 4,
                        ),
                    width: 86,
                    height: 70,
                  ),
                  child: Opacity(
                    opacity: searchAway * up,
                    child: Transform.rotate(
                      angle: sin(_ms / 330 + k) * .25,
                      child: const CardBack(),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: mineAt.dy + big.height / 2 + 20,
                child: Opacity(
                  opacity: searchAway * up,
                  child: Column(
                    children: [
                      Text(
                        _clock(_ms),
                        style: outlined(
                          FbdText.titleL.copyWith(
                            fontSize: 40,
                            height: 1,
                            color: FbdColors.paper,
                          ),
                          width: 9,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.text.searching,
                        style: FbdText.labelM.copyWith(color: FbdColors.ink),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.onCancel != null)
                Positioned(
                  left: -12,
                  // Where every screen has its cross.
                  top: (screen.top - 48) * (2 - up - searchAway),
                  child: FbdIconButton(
                    'close',
                    label: context.text.close,
                    onPressed: searching ? _cancel : () {},
                  ),
                ),
            ],
            Positioned.fromRect(
              rect: place(rivalAt, layout.crest(Side.away)),
              child: Transform.translate(
                offset: Offset(shake, 0),
                child: _crest(widget.rival, toTable),
              ),
            ),
            Positioned.fromRect(
              rect: place(mineAt, layout.crest(Side.home)),
              child: Transform.translate(
                offset: Offset(-shake, 0),
                child: _crest(widget.mine, toTable),
              ),
            ),
            if (versus > 0)
              Positioned(
                left: 0,
                right: 0,
                top: middle.dy - 34,
                child: Center(
                  child: Transform.scale(
                    scale: versus,
                    child: Text(
                      'VS',
                      style: outlined(
                        FbdText.titleL.copyWith(
                          fontSize: 56,
                          height: 1,
                          color: FbdColors.tierGold,
                        ),
                        width: 12,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );

  /// Wrapped in ink while it is big; on the table it is a plain crest.
  Widget _crest(Club club, double toTable) => Halo(
    color: FbdColors.ink.withValues(alpha: 1 - toTable),
    edge: 0,
    width: 6 * (1 - toTable),
    child: ClubCrest(club, hasEdge: true),
  );

  String _clock(double ms) {
    final s = (ms / 1000).floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}
