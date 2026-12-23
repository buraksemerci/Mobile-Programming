import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../app/pitch_theme.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/squad_card.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/formation.dart';
import '../plan/plan_layout.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/sim/engine/match_engine.dart';
import '../../core/sim/match_result.dart';
import 'penalty_kicks.dart';
import 'penalty_parts.dart';
import 'penalty_shootout.dart';
import 'pitch_painter.dart';
import 'replay.dart';

/// S8 · the match on a small pitch, as the engine played it. Nobody can skip
/// it: two phones watch the same match at the same time.
class MatchScreen extends StatefulWidget {
  const MatchScreen({
    super.key,
    required this.clubs,
    required this.me,
    required this.result,
    required this.players,
    required this.onOver,
    this.from = 0,
    this.isHalfTime = false,
    this.coach,
    this.speed = 1,
    this.keeper,
    this.hasCross = false,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final MatchResult result;

  /// Every card in the match, by id.
  final Map<String, PlayerCard> players;
  final VoidCallback onOver;

  /// The first period to show; the ones before it were shown already.
  final int from;

  /// Ends with the numbers of the first half and the turn to the coach.
  final bool isHalfTime;

  /// How my team stood on the coach's screen: the players walk from there
  /// to their kick-off places. Null starts with the players on the pitch.
  final ({Formation formation, List<PlayerCard> squad, List<int>? tired})?
  coach;

  /// How fast the play goes by. The way onto the pitch, the goals and the end
  /// keep their pace.
  final double speed;

  /// My own keeper, for the shoot-out.
  final KeeperLook? keeper;

  /// The board makes room for the way out at its left.
  final bool hasCross;

  /// Screen time left on the match screen that is showing; for the
  /// transition lab.
  static double debugLeftMs = double.infinity;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

/// Lengths of the parts around the play, in milliseconds.
const _introMs = 3700.0, _breakMs = 2200.0;
const _endMs = 1800.0;

/// Half time, after the whistle: the rival's grass comes to the middle, both
/// grasses part, the numbers pass by, the paper pitch grows.
const _comeAt = 700.0, _comeMs = 800.0, _partAt = 1500.0, _partMs = 800.0;
const _statsAt = 2300.0, _growAt = 5700.0, _growMs = 1100.0;
const _shoutMs = 2400.0, _concededMs = 1000.0, _whistleMs = 1100.0;

class _MatchScreenState extends State<MatchScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<Replay> _replays = [
    for (final r in widget.result.periods.skip(widget.from)) Replay(r),
  ];
  double _ms = 0;
  Duration _last = Duration.zero;
  bool _isDone = false;
  int _goalsFelt = 0;
  int _whistlesFelt = 0;
  int _kicksFelt = 0;

  Side get _me => widget.me;
  PitchTheme get _theme => PitchTheme.byIndex(widget.clubs[_me]!.pitch);
  PitchTheme get _rivalTheme {
    final theirs = PitchTheme.byIndex(widget.clubs[_me.other]!.pitch);
    return theirs == _theme ? _theme.other : theirs;
  }

  /// When each period starts, after the clash and the breaks between them.
  late final List<double> _starts = () {
    var at = _hasIntro ? _introMs : 0.0;
    final starts = <double>[];
    for (final r in _replays) {
      starts.add(at);
      at += r.lengthMs + _breakMs;
    }
    return starts;
  }();

  double get _playEnd => _starts.last + _replays.last.lengthMs;

  double get _totalMs =>
      _playEnd +
      (widget.isHalfTime ? _growAt + _growMs : _penaltiesMs + _endMs);

  /// The shoot-out after the last whistle; none in most matches.
  double get _penaltiesMs {
    final kicks = widget.result.penalties.length;
    return kicks == 0
        ? 0
        : PenaltyClock.lengthMs(kicks) + PenaltyFinale.lengthMs;
  }

  /// Time since the last penalty; 0 without any.
  double get _finaleMs => widget.isHalfTime || widget.result.penalties.isEmpty
      ? 0
      : _ms - _playEnd - PenaltyClock.lengthMs(widget.result.penalties.length);

  /// Screen time of every goal of this screen, with the side that scored.
  late final List<(double, Side)> _goals = [
    for (final (i, r) in _replays.indexed)
      for (final e in r.recording.events)
        if (e.kind == EngineEventKind.goal)
          (_starts[i] + r.startOf(e.tick), e.side),
  ];

  /// Kick-offs and the whistles at the end of each period.
  late final List<double> _whistles = [
    for (final (i, r) in _replays.indexed) ...[
      for (final t in r.kickOffs) _starts[i] + t,
      _starts[i] + r.lengthMs,
    ],
  ];

  /// Goals of the periods that were shown before this screen.
  late final int _goalsBefore = [
    for (final r in widget.result.periods.take(widget.from))
      for (final e in r.events)
        if (e.kind == EngineEventKind.goal) e,
  ].length;

  List<(double, Side)> get _goalsSoFar => [
    for (final g in _goals)
      if (g.$1 <= _ms) g,
  ];

  @override
  void initState() {
    super.initState();
    Sounds.enterStadium();
    _ticker = createTicker((elapsed) {
      final passed = (elapsed - _last).inMicroseconds / 1000;
      _last = elapsed;
      setState(() => _ms += passed * _pace);
      MatchScreen.debugLeftMs = _totalMs - _ms;
      _feel();
      if (_ms >= _totalMs && !_isDone) {
        _isDone = true;
        _ticker.stop();
        widget.onOver();
      }
    })..start();
  }

  @override
  void dispose() {
    Sounds.leaveStadium();
    _ticker.dispose();
    super.dispose();
  }

  /// A goal is watched for this long before the play speeds up again.
  static const _goalMs = 1300.0;

  double get _pace {
    if (widget.speed == 1 || _ms < _starts.first || _ms >= _playEnd) return 1;
    final goal = _goalsSoFar.lastOrNull;
    return goal != null && _ms - goal.$1 < _goalMs ? 1 : widget.speed;
  }

  /// The period on screen and the time in it.
  (int, double) get _now {
    for (var i = _replays.length - 1; i >= 0; i--) {
      if (_ms >= _starts[i]) return (i, _ms - _starts[i]);
    }
    return (0, 0);
  }

  void _feel() {
    final goals = _goalsSoFar.length;
    if (goals > _goalsFelt) {
      _goalsFelt = goals;
      Haptics.heavy();
      Sounds.play(_goalsSoFar.last.$2 == _me ? Sound.goal : Sound.miss);
    }
    final whistles = _whistles.where((t) => t <= _ms).length;
    if (whistles > _whistlesFelt) {
      _whistlesFelt = whistles;
      Haptics.medium();
      Sounds.play(
        whistles == _whistles.length ? Sound.fulltime : Sound.whistle,
        volume: .6,
      );
    }
    final kicks = widget.result.penalties;
    if (kicks.isNotEmpty && !widget.isHalfTime && _ms > _playEnd) {
      final decided = PenaltyClock.decided(_ms - _playEnd, kicks.length);
      while (_kicksFelt < decided) {
        final kick = kicks[_kicksFelt++];
        kick.scored ? Haptics.heavy() : Haptics.medium();
        Sounds.play(
          kick.scored == (kick.side == _me) ? Sound.goal : Sound.miss,
        );
      }
    }
  }

  PitchGeometry _geometry(Size size) {
    final room = size.height - 118 - 2 * 32 - 66;
    final width = min(size.width - 44, room / 1.5);
    return PitchGeometry(
      Rect.fromLTWH((size.width - width) / 2, 118 + 32, width, width * 1.5),
    );
  }

  /// How far a part of the walk-on that starts at [from] milliseconds and
  /// takes [length] has come.
  double _intro(double from, double length, [Curve curve = Curves.linear]) =>
      !_hasIntro ? 1 : curve.transform(((_ms - from) / length).clamp(0.0, 1.0));

  /// Each half starts as the first: from the coach's screen.
  bool get _hasIntro => widget.from == 0 || widget.coach != null;

  /// How far a part of half time that starts [from] milliseconds after the
  /// last whistle and takes [length] has come; 0 in a match without it.
  double _half(double from, double length, [Curve curve = Curves.linear]) =>
      !widget.isHalfTime
      ? 0
      : curve.transform(((_ms - _playEnd - from) / length).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: TableView(
        field: (size) => _geometry(size).rect,
        // The paper pitch of the table shrinks to the size of the match pitch.
        // ... and grows back at half time.
        shrink:
            _intro(300, 900, Curves.easeInOutCubic) *
            (1 - _half(_growAt, _growMs, Curves.easeInOutCubic)),
        builder: (context, size) {
          final (period, t) = _now;
          final replay = _replays[period];
          final (index, between) = replay.at(t);
          final frames = replay.recording.frames;
          final frame = frames[index];
          final next = frames[min(index + 1, frames.length - 1)];
          final geometry = _geometry(size);
          final screen = TableScreen.of(context);
          // Far enough up to leave the screen, past the notch.
          final boardAway = 112 - screen.top + 12;
          final board =
              _intro(2600, 600, Curves.easeOutCubic) -
              _half(_growAt, 600, Curves.easeInCubic);
          final grow = _half(_growAt, _growMs);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: PitchPainter(
                    _scene(period, t, frame, next, between, geometry),
                    geometry,
                  ),
                ),
              ),
              if (_ms < _introMs && _hasIntro)
                ..._walkOn(
                  size,
                  geometry,
                  replay.recording.frames.first,
                  TableScreen.of(context),
                ),
              if (grow > 0) ..._walkOff(size, geometry, frame),
              Positioned(
                left: widget.hasCross ? 38 : 0,
                right: 0,
                top: -boardAway * (1 - board),
                height: 112,
                child: _board(replay.recording, frame),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 94,
                height: 26,
                child: Center(child: _word(context.text)),
              ),
              Positioned(
                left: 20,
                right: 20,
                top: geometry.rect.bottom + 36,
                bottom: 0,
                child: Opacity(opacity: 1 - grow, child: _scorers()),
              ),
              if (_ms > _playEnd &&
                  widget.result.penalties.isNotEmpty &&
                  !widget.isHalfTime)
                Positioned.fromRect(
                  rect: geometry.rect.inflate(PitchGeometry.rim),
                  child: PenaltyShootout(
                    clubs: widget.clubs,
                    me: _me,
                    kicks: widget.result.penalties,
                    players: widget.players,
                    theme: _theme,
                    ms: _ms - _playEnd,
                    keeper: widget.keeper,
                  ),
                ),
              if (_finaleMs case final ms when ms > 0)
                Positioned.fromRect(
                  rect: geometry.rect.inflate(PitchGeometry.rim),
                  child: ClipRect(
                    child: PenaltyFinale(
                      clubs: widget.clubs,
                      me: _me,
                      kicks: widget.result.penalties,
                      ms: ms,
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _Overlay(
                      this,
                      geometry,
                      context.text,
                      Directionality.of(context),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  PitchScene _scene(
    int period,
    double t,
    Frame frame,
    Frame next,
    double between,
    PitchGeometry geometry,
  ) {
    final replay = _replays[period];
    final frames = replay.recording.frames;
    final (index, _) = replay.at(t);
    final trail = <Offset>[];
    for (var i = index; i >= 0 && i > index - 14 && frames[i].shot; i--) {
      trail.insert(0, Offset(frames[i].ballX, frames[i].ballY));
    }
    // The net waves where the last goal went in.
    var wave = 0.0, top = false, x = 0.0;
    for (final e in replay.recording.events.reversed) {
      if (e.kind != EngineEventKind.goal || e.tick > index) continue;
      final since = (t - replay.startOf(e.tick)) / 1000;
      if (since < 2) {
        wave = 4.5 * sin(since * 13) * exp(-since * 2.6);
        top = e.side == _me;
        x = geometry.at(pitchWidth / 2 + e.goalX, 0, _me.index).dx;
      }
      break;
    }
    final (rivalTo, mineFrom, drawn) = _grasses(geometry);
    final shout = _goalsSoFar.where((g) => g.$2 == _me).lastOrNull;
    var fade = 0.0;
    if (shout != null) {
      final u = (_ms - shout.$1) / _shoutMs;
      if (u >= 0 && u <= 1) fade = min(1.0, min(u * 4, (1 - u) * 6));
    }
    return PitchScene(
      frame: frame,
      next: next,
      between: between,
      mySide: _me.index,
      theme: _theme,
      rivalTheme: _rivalTheme,
      rivalTo: rivalTo,
      mineFrom: mineFrom,
      drawn: drawn,
      rivalAway: _half(_partAt, _partMs, Curves.easeInOutCubic),
      showBall: _half(_comeAt, 1) == 0,
      showPlayers: (_ms >= _introMs || !_hasIntro) && _half(_growAt, 1) == 0,
      trail: trail,
      netWave: wave,
      netTop: top,
      netX: x,
      ballTurn: frame.ballX * .9 + frame.ballY * .7,
      fade: fade,
    );
  }

  /// Where both grasses lie and how much of the lines shows: they meet over
  /// the paper before kick-off, and at half time they meet and part again.
  (double, double, double) _grasses(PitchGeometry geometry) {
    final height =
        geometry.rect.height +
        2 * (PitchGeometry.rim + PitchGeometry.goalDepth);
    if (_hasIntro && _ms < _introMs) {
      final c = _intro(1200, 1900);
      if (c == 0) return (0, 1, 0);
      final drawn = ((c - .55) / .45).clamp(0.0, 1.0);
      if (c < .3) {
        final come = pow(c / .3, 3).toDouble();
        return (.5 * come, 1 - .5 * come, drawn);
      }
      final hit = (c - .3) / .7;
      final push = ((hit - .3) / .7).clamp(0.0, 1.0);
      final shake = hit < .2 ? sin(hit * 120) * 7 * (1 - hit * 5) : 0.0;
      final line = .5 - .5 * push * push * (3 - 2 * push) + shake / height;
      return (line, line, drawn);
    }
    if (widget.isHalfTime && _ms > _playEnd + _comeAt) {
      final come = _half(_comeAt, _comeMs, Curves.easeOutCubic);
      final part = _half(_partAt, _partMs, Curves.easeInOutCubic);
      if (part == 0) {
        final since = (_ms - _playEnd - _comeAt - _comeMs) / 1000;
        final shake = since > 0 ? sin(since * 50) * 6 * exp(-since * 9) : 0.0;
        final line = .5 * come + shake / height;
        return (line, line, 1);
      }
      return (.5 * (1 - part), .5 + .5 * part, 1 - part);
    }
    return (0, 0, 1);
  }

  // --------------------------------------------------------------- walk-on

  /// The cards of the coach's screen shrink into the players on their kick-off
  /// places; the rival's players, never seen as cards, drop in from the top.
  List<Widget> _walkOn(
    Size size,
    PitchGeometry geometry,
    Frame kickOff,
    Rect screen,
  ) {
    final coach = widget.coach;
    Offset spot(int i) =>
        geometry.at(kickOff.xy[2 * i], kickOff.xy[2 * i + 1], _me.index);
    final mine = [for (var i = 0; i < 7; i++) _me.index * 7 + i];
    final theirs = [for (var i = 0; i < 7; i++) _me.other.index * 7 + i];

    Widget dot(Offset at, Color fill, Color edge) => Positioned.fromRect(
      rect: Rect.fromCircle(center: at, radius: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          border: Border.all(color: edge, width: 1.6),
        ),
      ),
    );

    final cards = <Widget>[];
    if (coach != null) {
      final places = _coachPlaces(size, tired: coach.tired);
      for (var k = 0; k < 7; k++) {
        final m = _intro(300 + k * 40, 1100, Curves.easeInOutCubic);
        cards.add(_shrinking(places[k], spot(mine[k]), m));
      }
    } else {
      for (final (k, i) in mine.indexed) {
        final m = _intro(2600 + k * 50, 600, Curves.easeOutBack);
        if (m > 0) {
          cards.add(
            dot(
              Offset.lerp(Offset(spot(i).dx, screen.bottom + 30), spot(i), m)!,
              FbdColors.paper,
              FbdColors.ink,
            ),
          );
        }
      }
    }
    for (final (k, i) in theirs.indexed) {
      final m = _intro(2700 + k * 50, 600, Curves.easeOutBack);
      if (m > 0) {
        cards.add(
          dot(
            Offset.lerp(Offset(spot(i).dx, screen.top - 30), spot(i), m)!,
            FbdColors.accent,
            FbdColors.paper,
          ),
        );
      }
    }
    return cards;
  }

  /// My keeper and outfield players as they stand on the coach's screen,
  /// with the bench drawer shut.
  List<(Rect, Widget)> _coachPlaces(Size size, {List<int>? tired}) {
    final coach = widget.coach!;
    final kit = Kit.of(widget.clubs[_me]!);
    final layout = PlanLayout(
      size,
      substitutes: coach.squad.length - Formation.teamSize,
    );
    Rect cardOf(Rect place) => Rect.fromLTWH(
      place.center.dx - SquadCard.size.width / 2,
      place.bottom - SquadCard.size.height,
      SquadCard.size.width,
      SquadCard.size.height,
    );
    return [
      (cardOf(layout.keeperWith(0)), KeeperSquadCard(kit: kit)),
      for (var slot = 0; slot < Formation.teamSize; slot++)
        (
          cardOf(layout.slot(coach.formation, slot)),
          SquadCard(
            coach.squad[slot],
            kit: kit,
            tired: tired?[slot].toDouble(),
          ),
        ),
    ];
  }

  /// A card at [m] 0 that becomes the player's dot at [m] 1.
  Widget _shrinking((Rect, Widget) card, Offset dot, double m) {
    final round = ((m - .55) / .45).clamp(0.0, 1.0);
    return Positioned.fromRect(
      rect: Rect.lerp(card.$1, Rect.fromCircle(center: dot, radius: 8), m)!,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(1 + 7 * round * round),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (round < 1)
              Opacity(
                opacity: 1 - round,
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox.fromSize(
                    size: SquadCard.size,
                    child: card.$2,
                  ),
                ),
              ),
            if (round > 0)
              Opacity(
                opacity: round,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: FbdColors.paper,
                    shape: BoxShape.circle,
                    border: Border.fromBorderSide(
                      BorderSide(color: FbdColors.ink, width: 1.6),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// At half time my players grow from their dots into their own cards, on
  /// their places of the coach's screen, while the paper pitch grows.
  List<Widget> _walkOff(Size size, PitchGeometry geometry, Frame last) {
    if (widget.coach == null) return const [];
    // As the coach's screen shows them at first: still at full strength.
    final places = _coachPlaces(
      size,
      tired: List.filled(widget.coach!.squad.length, 0),
    );
    return [
      for (var k = 0; k < 7; k++)
        _shrinking(
          places[k],
          geometry.at(
            last.xy[2 * (_me.index * 7 + k)],
            last.xy[2 * (_me.index * 7 + k) + 1],
            _me.index,
          ),
          1 - _half(_growAt + k * 30, _growMs - 200, Curves.easeInOutCubic),
        ),
    ];
  }

  // ------------------------------------------------------------------ board

  Widget _board(Recording recording, Frame frame) {
    final mine = frame.score[_me.index], theirs = frame.score[_me.other.index];
    final last = _goalsSoFar.lastOrNull;
    final pop = last == null
        ? 0.0
        : (1 - (_ms - last.$1) / 600).clamp(0.0, 1.0);

    Widget number(int value, Side side) {
      final lead = (side == _me ? mine - theirs : theirs - mine).clamp(0, 3);
      final scored = pop > 0 && last!.$2 == side;
      final size = 46 * (1 + .12 * lead) * (scored ? 1 + .45 * pop : 1);
      final style = FbdText.titleL.copyWith(fontSize: size, height: 1);
      return Stack(
        alignment: Alignment.center,
        children: [
          Text(
            '$value',
            style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 12
                ..strokeJoin = StrokeJoin.round
                ..color = FbdColors.ink,
            ),
          ),
          Text(
            '$value',
            style: style.copyWith(
              color: scored ? FbdColors.tierGold : FbdColors.paper,
            ),
          ),
        ],
      );
    }

    double turn(Side side) {
      final scored = pop > 0 && last!.$2 == side;
      return scored ? sin((_ms - last.$1) / 1000 * 38) * .13 * pop : 0;
    }

    final holder = frame.owner >= 0 ? frame.owner ~/ 7 : frame.deadSide;
    // Nobody has the ball any more once the penalties start.
    final isPlayed =
        _ms > _playEnd &&
        !widget.isHalfTime &&
        widget.result.penalties.isNotEmpty;
    String name(Side side) {
      if (isPlayed) return '';
      final i = frame.lastTouch[side.index];
      final card = i < 0 ? null : widget.players[recording.ids[i]];
      return card == null ? '' : nameUpperCase(card.name.split(' ').last);
    }

    final pressure = (frame.pressure * (_me == Side.home ? 1 : -1)).clamp(
      -.9,
      .9,
    );
    return ScoreBoard(
      left: widget.clubs[_me]!,
      right: widget.clubs[_me.other]!,
      leftTurn: turn(_me),
      rightTurn: turn(_me.other),
      children: [
        Positioned(
          top: 22,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 54, child: Center(child: number(mine, _me))),
              Text('–', style: FbdText.titleM.copyWith(color: FbdColors.paper)),
              SizedBox(
                width: 54,
                child: Center(child: number(theirs, _me.other)),
              ),
            ],
          ),
        ),
        for (final side in [_me, _me.other])
          Positioned(
            top: 38,
            left: side == _me ? 80 : null,
            right: side == _me ? null : 80,
            width: 50,
            child: Column(
              children: [
                SizedBox(
                  height: 16,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name(side),
                      style: FbdText.labelS.copyWith(
                        color: holder == side.index
                            ? FbdColors.paper
                            : FbdColors.disabledText,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 18,
                  height: 18,
                  child: holder == side.index && !isPlayed
                      ? CustomPaint(
                          painter: _BallIcon(frame.ballX + frame.ballY),
                        )
                      : null,
                ),
              ],
            ),
          ),
        Positioned(
          top: 64,
          child: Text(
            frame.extra > 0
                ? "${frame.minute}+${frame.extra}'"
                : "${frame.minute}'",
            style: FbdText.labelM.copyWith(
              color: frame.extra > 0 ? FbdColors.tierGold : FbdColors.paper,
            ),
          ),
        ),
        Positioned(
          top: 82,
          width: 74,
          height: 4,
          child: Row(
            children: [
              Expanded(
                flex: (50 + pressure * 50).round(),
                child: const ColoredBox(color: FbdColors.paper),
              ),
              const SizedBox(width: 2),
              Expanded(
                flex: (50 - pressure * 50).round(),
                child: const ColoredBox(color: FbdColors.accent),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _word(AppText text) {
    if (_ms >= _playEnd && _ms < _playEnd + 1400) {
      return Text(
        widget.isHalfTime ? text.halfTime : text.fullTime,
        style: FbdText.titleM.copyWith(fontSize: 17, color: FbdColors.ink),
      );
    }
    final (period, t) = _now;
    final replay = _replays[period];
    final (index, _) = replay.at(t);
    for (final e in replay.recording.events.reversed) {
      if (e.tick > index) continue;
      if (t - replay.startOf(e.tick) > 1300) break;
      final word = switch (e.kind) {
        EngineEventKind.interception => text.wordInterception,
        EngineEventKind.save => text.saved,
        EngineEventKind.miss => text.wide,
        EngineEventKind.block => text.wordBlock,
        EngineEventKind.foul => text.wordFoul,
        EngineEventKind.clearance => text.wordClearance,
        EngineEventKind.post => text.wordPost,
        EngineEventKind.corner => text.wordCorner,
        EngineEventKind.shot => text.wordShot,
        EngineEventKind.goal => null,
      };
      if (word == null) break;
      return Text(
        word,
        style: FbdText.titleM.copyWith(
          fontSize: 17,
          color: e.side == _me ? FbdColors.ink : FbdColors.accent,
        ),
      );
    }
    return const SizedBox.shrink();
  }

  /// One line for each scorer, mine on the left; more lines get smaller.
  Widget _scorers() {
    final goals = [
      for (final e in widget.result.events)
        if (e.type == MatchEventType.goal) e,
    ].take(_goalsBefore + _goalsSoFar.length).toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final side in [_me, _me.other])
          Expanded(
            child: ScorerList(
              goals: [
                for (final e in goals)
                  if (e.side == side) e,
              ],
              players: widget.players,
              color: side == _me ? FbdColors.ink : FbdColors.accent,
              alignEnd: side != _me,
            ),
          ),
      ],
    );
  }
}

/// The scorers of one side, each with the minutes of his goals.
class ScorerList extends StatelessWidget {
  const ScorerList({
    super.key,
    required this.goals,
    required this.players,
    required this.color,
    required this.alignEnd,
  });

  final List<MatchEvent> goals;
  final Map<String, PlayerCard> players;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final byPlayer = <String, List<String>>{};
    for (final e in goals) {
      final card = players[e.playerId];
      final name = card == null ? '' : nameUpperCase(card.name.split(' ').last);
      final minute = e.extra > 0 ? "${e.minute}+${e.extra}'" : "${e.minute}'";
      byPlayer
          .putIfAbsent(name, () => [])
          .add(e.isOwnGoal ? '$minute (${context.text.ownGoalShort})' : minute);
    }
    final lines = [
      for (final MapEntry(:key, :value) in byPlayer.entries)
        '$key ${value.join(' ')}',
    ];
    final size = min(15.0, 64 / max(1, lines.length) / 1.2);
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              line,
              style: FbdText.titleM.copyWith(fontSize: size, color: color),
            ),
          ),
      ],
    );
  }
}

class _BallIcon extends CustomPainter {
  const _BallIcon(this.turn);
  final double turn;

  @override
  void paint(Canvas canvas, Size size) =>
      paintBall(canvas, size.center(Offset.zero), size.width / 2, turn);

  @override
  bool shouldRepaint(_BallIcon old) => old.turn != turn;
}

/// What runs over everything: the whistle, my goal across the whole screen, a
/// short goal against me and the half-time numbers.
class _Overlay extends CustomPainter {
  _Overlay(this.s, this.geometry, this.text, this.direction);

  final _MatchScreenState s;
  final PitchGeometry geometry;
  final AppText text;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final ms = s._ms, r = geometry.rect;
    for (final t in s._whistles) {
      final u = (ms - t) / _whistleMs;
      if (u < 0 || u > 1) continue;
      final inn = min(1.0, u / .16), out = max(0.0, (u - .82) / .18);
      final k = u < .16 ? inn + .25 * sin(pi * inn) : 1 - out * out;
      if (k <= 0) continue;
      canvas.save();
      canvas.translate(r.center.dx, r.top + r.height * .3);
      if (u > .16 && u < .82) canvas.rotate(sin((u - .16) * 55) * .05);
      canvas.scale(k);
      paintWhistle(
        canvas,
        Offset.zero,
        110,
        blow: u > .2 && u < .8 ? (u - .2) * 6 : 0,
      );
      canvas.restore();
    }
    for (final (t, side) in s._goals) {
      final mine = side == s._me;
      final u = (ms - t) / (mine ? _shoutMs : _concededMs);
      if (u < 0 || u > 1) continue;
      if (mine) {
        _shout(canvas, size, u, r.center.dy);
      } else {
        final p = TextPainter(
          text: TextSpan(
            text: text.goal,
            style: FbdText.titleL.copyWith(
              fontSize: 84,
              color: Colors.white.withValues(alpha: min(1, (1 - u) * 4)),
            ),
          ),
          textDirection: direction,
        )..layout();
        p.paint(canvas, r.center - Offset(p.width / 2, p.height / 2));
      }
    }
    if (s.widget.isHalfTime) _stats(canvas, ms - s._playEnd);
  }

  /// White on the pitch, the club's colour beside it, from right to left.
  void _shout(Canvas canvas, Size size, double u, double y) {
    final kit = s.widget.clubs[s._me]!.crest.kit;
    final colour = Color(kit.primary);
    final beside = colour.computeLuminance() > .6
        ? Color(kit.secondary)
        : colour;
    TextPainter make(Color c) => TextPainter(
      text: TextSpan(
        text: text.goalShout,
        style: FbdText.titleL.copyWith(fontSize: 176, height: 1, color: c),
      ),
      textDirection: direction,
    )..layout();
    final white = make(Colors.white), side = make(beside);
    final at = Offset(
      size.width - (size.width + white.width) * u,
      y - white.height / 2,
    );
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(geometry.rect),
    );
    side.paint(canvas, at);
    canvas.restore();
    canvas.save();
    canvas.clipRect(geometry.rect);
    white.paint(canvas, at);
    canvas.restore();
  }

  /// The numbers of the first half on the paper pitch: row after row in
  /// from the right, a pause in the middle, out to the left.
  void _stats(Canvas canvas, double t) {
    final at = t - _statsAt;
    if (at < 0 || t > _growAt) return;
    final r = geometry.rect, width = s.context.size?.width ?? 500;
    double ease(double u, Curve c) => c.transform(u.clamp(0.0, 1.0));
    paintStats(
      canvas,
      Rect.fromCenter(center: r.center, width: r.width - 24, height: 5 * 50),
      s.widget.result,
      s._me,
      text,
      direction,
      rows: 5,
      shift: (i) =>
          (1 - ease((at - i * 110) / 520, Curves.easeOutCubic)) * width -
          ease((at - 2500 - i * 110) / 450, Curves.easeInCubic) * width,
    );
  }

  @override
  bool shouldRepaint(_Overlay old) => true;
}

/// Statistics of both sides as numbers with a bar under each.
void paintStats(
  Canvas canvas,
  Rect box,
  MatchResult result,
  Side me,
  AppText text,
  TextDirection direction, {
  required int rows,
  double Function(int row)? show,
  double Function(int row)? shift,
}) {
  final st = result.stats;
  List<int> pair(String key) => [
    st[key]?[me.index] ?? 0,
    st[key]?[me.other.index] ?? 0,
  ];
  final home = result.homePossession;
  final tackles = pair('tackles'), cuts = pair('interceptions');
  final all = [
    (text.statShots, pair('shots'), ''),
    (
      text.statPossession,
      me == Side.home ? [home, 100 - home] : [100 - home, home],
      '%',
    ),
    (text.statTackles, [tackles[0] + cuts[0], tackles[1] + cuts[1]], ''),
    (text.statPasses, pair('completed'), ''),
    (text.statCorners, pair('corners'), ''),
  ];
  final h = box.height / rows;
  for (final (i, (label, v, unit)) in all.take(rows).indexed) {
    final k = show?.call(i) ?? 1;
    if (k <= 0) continue;
    canvas.save();
    canvas.translate(shift?.call(i) ?? 0, (1 - k) * 50);
    final y = box.top + i * h;
    void write(String s, TextStyle style, double x, double anchor) {
      final p = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: direction,
      )..layout();
      p.paint(canvas, Offset(x - p.width * anchor, y));
    }

    final ink = FbdColors.ink.withValues(alpha: k);
    final red = FbdColors.accent.withValues(alpha: k);
    write('$unit${v[0]}', FbdText.titleM.copyWith(color: ink), box.left, 0);
    write('$unit${v[1]}', FbdText.titleM.copyWith(color: red), box.right, 1);
    write(label, FbdText.labelS.copyWith(color: ink), box.center.dx, .5);
    final total = v[0] + v[1], a = total == 0 ? .5 : v[0] / total;
    final bar = y + 30;
    canvas
      ..drawRect(
        Rect.fromLTWH(box.left, bar, box.width * a - 1, 5),
        Paint()..color = ink,
      )
      ..drawRect(
        Rect.fromLTRB(box.left + box.width * a + 1, bar, box.right, bar + 5),
        Paint()..color = red,
      );
    canvas.restore();
  }
}
