import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../app/widgets/leave_match.dart';
import '../../app/pitch_theme.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/squad_card.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';
import '../../core/sim/penalty_duel.dart';
import 'penalty_parts.dart';
import 'penalty_scene.dart';

/// A shoot-out that both players play: my kicks over the ball, the rival's
/// out of my goal. Each kick waits for my swipe, but not for ever.
class PenaltyScreen extends StatefulWidget {
  const PenaltyScreen({
    super.key,
    required this.clubs,
    required this.me,
    required this.duel,
    required this.rivalZone,
    required this.onOver,
    this.onDecided,
    this.keeper,
    this.onAgain,
    this.onLeave,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final PenaltyDuel duel;

  /// What the rival picks for this kick, given mine; both as the taker sees
  /// the goal.
  final Future<PenaltyZone> Function(PenaltyZone mine) rivalZone;

  /// Told as soon as there is a winner, before it is shown.
  final ValueChanged<List<PenaltyKick>>? onDecided;

  /// The last picture has been seen, or the player leaves the practice.
  final VoidCallback onOver;

  /// My own keeper.
  final KeeperLook? keeper;

  /// Only in practice: the end stays until the player chooses, and he may
  /// leave at any time.
  final VoidCallback? onAgain;

  /// Gives up a match against the bot; null when the player may not.
  final VoidCallback? onLeave;

  /// Time to choose; the first kick on each side of the ball has more.
  static const chooseMs = 4000.0, firstChooseMs = 9000.0;

  /// The view turns from one goal to the other.
  static const turnMs = 520.0;

  @override
  State<PenaltyScreen> createState() => _PenaltyScreenState();
}

enum _Phase { turn, choose, wait, play, finale }

class _PenaltyScreenState extends State<PenaltyScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Runs on for ever.
  double _idle = 0;

  /// Time in this phase.
  double _t = 0;
  _Phase _phase = _Phase.turn;

  PenaltyZone? _aim;
  Offset? _dragFrom;
  PenaltyKick? _kick;
  late PlayerCard _taker = _duel.taker;
  late Side _side = _duel.side;
  late bool _isDecisive = _duel.isDecisive;

  /// What is turned away from.
  ({Side side, PlayerCard taker, PenaltyKick kick})? _before;
  final _seen = <Side>{};
  bool _isHit = false, _isFelt = false, _isOver = false;
  int _beats = 0;

  bool get _canLeave => widget.onAgain != null || widget.onLeave != null;
  PenaltyDuel get _duel => widget.duel;
  Side get _me => widget.me;
  bool get _isMine => _side == _me;
  double get _chooseMs => _seen.contains(_side)
      ? PenaltyScreen.chooseMs
      : PenaltyScreen.firstChooseMs;

  @override
  void initState() {
    super.initState();
    Sounds.enterStadium();
    _ticker = createTicker((elapsed) {
      // A phone that was away does not lose its turn at once.
      final passed = min(100.0, (elapsed - _last).inMicroseconds / 1000);
      _last = elapsed;
      // Nothing goes on behind the question whether to leave.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      setState(() => _step(passed));
    })..start();
  }

  @override
  void dispose() {
    Sounds.leaveStadium();
    _ticker.dispose();
    super.dispose();
  }

  void _go(_Phase phase) {
    _phase = phase;
    _t = 0;
  }

  void _step(double passed) {
    _idle += passed;
    // The kick that can end it all takes its time.
    final isSlow =
        _isDecisive && _phase == _Phase.play && _t < PenaltyTimes.arrives;
    _t += isSlow ? passed * .55 : passed;
    switch (_phase) {
      case _Phase.turn:
        if (_t >= PenaltyScreen.turnMs) {
          _before = null;
          _go(_Phase.choose);
          Sounds.play(Sound.whistle, volume: .5);
        }
      case _Phase.choose:
        if (_isDecisive && _t ~/ 800 > _beats) {
          _beats++;
          Haptics.light();
        }
        if (_t >= _chooseMs) {
          _choose(_aim ?? PenaltyZone.values[Random().nextInt(6)]);
        }
      case _Phase.wait:
        break;
      case _Phase.play:
        if (_t >= PenaltyTimes.shot && !_isHit) {
          _isHit = true;
          Sounds.play(Sound.kick);
        }
        if (_t >= PenaltyTimes.arrives && !_isFelt) {
          _isFelt = true;
          final kick = _kick!;
          kick.isWide ? Haptics.medium() : Haptics.heavy();
          Sounds.play(
            _isMine != kick.scored
                ? Sound.miss
                : _isMine || kick.isWide
                ? Sound.goal
                : Sound.save,
          );
        }
        if (_t >= PenaltyTimes.over) _next();
      case _Phase.finale:
        if (_t >= PenaltyFinale.lengthMs + 900 &&
            !_isOver &&
            widget.onAgain == null) {
          _isOver = true;
          widget.onOver();
        }
    }
  }

  /// [zone] is what I pointed at, as I see it.
  Future<void> _choose(PenaltyZone zone) async {
    if (_phase != _Phase.choose) return;
    Haptics.medium();
    _aim = zone;
    _dragFrom = null;
    _go(_Phase.wait);
    final mine = _isMine ? zone : zone.mirrored;
    final rival = await widget.rivalZone(mine);
    if (!mounted) return;
    setState(() {
      _kick = _duel.play(
        shot: _isMine ? mine : rival,
        dive: _isMine ? rival : mine,
      );
      _seen.add(_side);
      _isHit = _isFelt = false;
      _go(_Phase.play);
    });
    if (_duel.isOver) widget.onDecided?.call(_duel.kicks);
  }

  void _next() {
    if (_duel.isOver) return _go(_Phase.finale);
    _before = (side: _side, taker: _taker, kick: _kick!);
    _side = _duel.side;
    _taker = _duel.taker;
    _isDecisive = _duel.isDecisive;
    _kick = null;
    _aim = null;
    _beats = 0;
    _go(_Phase.turn);
  }

  void _drag(Offset at, PenaltyLayout layout) {
    if (_phase != _Phase.choose || _dragFrom == null) return;
    final aim = layout.aimOf(at - _dragFrom!);
    if (aim == _aim) return;
    if (aim != null) Haptics.select();
    setState(() => _aim = aim);
  }

  void _tap(Offset at, PenaltyLayout layout) {
    if (_phase == _Phase.choose && layout.goal.inflate(24).contains(at)) {
      _choose(layout.zoneAt(at));
    }
  }

  Widget _scene(
    Size size,
    EdgeInsets padding, {
    required Side side,
    required PlayerCard taker,
    PenaltyKick? kick,
    double? t,
    PenaltyZone? aim,
    double? left,
  }) => PenaltyScene(
    layout: PenaltyLayout(size, padding, isTaker: side == _me),
    theme: PitchTheme.byIndex(widget.clubs[_me]!.pitch),
    keeperKit: Kit.of(widget.clubs[side.other]!),
    taker: taker,
    takerKit: Kit.of(widget.clubs[side]!),
    idle: _idle,
    kick: kick,
    t: t,
    aim: aim,
    left: left,
    isHinting: _phase == _Phase.choose && !_seen.contains(side),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    // The stand behind the clock of the phone is dark.
    child: AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Material(
        type: MaterialType.transparency,
        child: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(
            builder: (context, box) =>
                _table(context, box.biggest, MediaQuery.paddingOf(context)),
          ),
        ),
      ),
    ),
  );

  Widget _table(BuildContext context, Size size, EdgeInsets padding) {
    final w = size.width, h = size.height;
    final layout = PenaltyLayout(size, padding, isTaker: _isMine);
    final turn = _phase == _Phase.turn
        ? Curves.easeInOutCubic.transform(min(1.0, _t / PenaltyScreen.turnMs))
        : 1.0;
    final isFirst = _phase == _Phase.turn && _before == null;
    final isPlay = _phase == _Phase.play || _phase == _Phase.finale;
    final playT = _phase == _Phase.finale ? PenaltyTimes.over + _t : _t;
    final hasResult = isPlay && playT >= PenaltyTimes.arrives;
    final shown = _kick != null && !hasResult
        ? _duel.kicks.take(_duel.kicks.length - 1).toList()
        : _duel.kicks;
    final round =
        (_kick == null ? _duel.kicks.length : _duel.kicks.length - 1) ~/ 2 + 1;
    // My goal is behind me: the view turns to the left to see it.
    final way = _isMine ? 1.0 : -1.0;
    final beat = _isDecisive && _phase != _Phase.turn && !hasResult
        ? 1.035 + .012 * sin(_idle / 800 * 2 * pi)
        : 1.0;
    final cards = isFirst
        ? 0.0
        : _phase == _Phase.finale
        ? 1.0 - min(1.0, _t / 250)
        : turn;
    final bottom = max(padding.bottom, 10.0) + 4;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_before case final before?)
            Transform.translate(
              offset: Offset(-way * w * turn, 0),
              child: _scene(
                size,
                padding,
                side: before.side,
                taker: before.taker,
                kick: before.kick,
                t: PenaltyTimes.over,
              ),
            ),
          Transform.translate(
            offset: isFirst
                ? Offset(0, h * (1 - turn))
                : Offset(way * w * (1 - turn), 0),
            child: GestureDetector(
              key: const ValueKey('penalty-field'),
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) => _dragFrom = d.localPosition,
              onPanUpdate: (d) => _drag(d.localPosition, layout),
              onPanEnd: (_) {
                _dragFrom = null;
                if (_aim case final aim?) _choose(aim);
              },
              onTapUp: (d) => _tap(d.localPosition, layout),
              child: Transform.scale(
                scale: beat,
                child: _scene(
                  size,
                  padding,
                  side: _side,
                  taker: _taker,
                  kick: isPlay ? _kick : null,
                  t: isPlay ? playT : null,
                  aim: _aim,
                  left: _phase == _Phase.choose
                      ? 1.0 - min(1.0, _t / _chooseMs)
                      // Going round while the rival still chooses.
                      : _phase == _Phase.wait && _t > 400
                      ? (_t - 400) / 1200 % 1
                      : null,
                ),
              ),
            ),
          ),
          if (_isDecisive && _phase != _Phase.finale)
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 1.05,
                    stops: [.55, 1],
                    colors: [Color(0x0014293A), Color(0xCC14293A)],
                  ),
                ),
              ),
            ),
          if (hasResult && _phase == _Phase.play)
            PenaltyWord(
              kick: _kick!,
              isGood: _isMine == _kick!.scored,
              top: h * (_isMine ? .56 : .50) - 46,
              size: 74,
              shown: Curves.easeOutBack.transform(
                min(1.0, (_t - PenaltyTimes.arrives) / 220),
              ),
            ),
          IgnorePointer(
            child: Stack(
              children: [
                PenaltyTaker(
                  card: _taker,
                  club: widget.clubs[_side]!,
                  isMine: _isMine,
                  width: .56 * w,
                  shown: cards,
                  bottom: bottom,
                ),
                _keeperCard(cards, bottom),
              ],
            ),
          ),
          if (_phase == _Phase.finale)
            PenaltyFinale(
              clubs: widget.clubs,
              me: _me,
              kicks: _duel.kicks,
              ms: _t,
            ),
          for (final (row, side) in [_me, _me.other].indexed)
            Positioned(
              left: _canLeave ? 8 + LeaveCross.width : 12,
              right: 12,
              top:
                  padding.top +
                  8 +
                  row * 42 -
                  (isFirst ? (1 - turn) * (padding.top + 110) : 0),
              height: 36,
              child: PenaltyRow(
                club: widget.clubs[side]!,
                kicks: shown,
                side: side,
                isMine: side == _me,
                round: round,
              ),
            ),
          if (_canLeave)
            Positioned(
              left: 8,
              top: padding.top,
              child: LeaveCross(
                color: FbdColors.paper,
                hasQuestion: _phase != _Phase.finale,
                onLeave: widget.onLeave ?? widget.onOver,
              ),
            ),
          if (widget.onAgain case final onAgain?) ...[
            if (_phase == _Phase.finale && _t > 1300)
              Positioned(
                left: 20,
                right: 20,
                bottom:
                    bottom +
                    10 -
                    140 *
                        (1 -
                            Curves.easeOutCubic.transform(
                              min(1.0, (_t - 1300) / 420),
                            )),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: FbdButton(
                        context.text.home,
                        style: FbdButtonStyle.secondary,
                        onPressed: widget.onOver,
                      ),
                    ),
                    Expanded(
                      child: FbdButton(
                        context.text.rematch,
                        onPressed: onAgain,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// The keeper of this kick, across from the taker.
  Widget _keeperCard(double shown, double bottom) {
    final size = SquadCard.size * .86;
    final place = 14 - (1 - shown) * (size.width + 14);
    return Positioned(
      left: _isMine ? null : place,
      right: _isMine ? place : null,
      bottom: bottom,
      width: size.width,
      height: size.height,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: SquadCard.size,
          child: KeeperSquadCard(
            kit: Kit.of(widget.clubs[_side.other]!),
            look: _isMine ? null : widget.keeper,
          ),
        ),
      ),
    );
  }
}
