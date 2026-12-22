import 'dart:math' show Random, max, min;

import '../../models/formation.dart';
import '../../models/keeper.dart';
import '../../models/player_card.dart';
import '../../models/side.dart';
import '../../models/tactic.dart';
import '../../models/team_plan.dart';
import '../team_score.dart';
import 'exact_math.dart';

/// The pitch in metres. Home attacks towards y = [length].
const pitchWidth = 40.0;
const pitchLength = 60.0;
const goalHalfWidth = 3.2;

/// One step of the simulation, in seconds of play.
const step = 0.05;

/// Seconds of play in a half; the clock shows 45 minutes for them.
const halfSeconds = 40.0;

const _w = pitchWidth, _l = pitchLength, _gw = goalHalfWidth;

/// Where each player of a formation stands, the keeper first: across the
/// pitch and up from his own goal line, both from 0 to 1.
const _anchors = {
  Formation.f231: [
    (.5, .04),
    (.3, .2),
    (.7, .2),
    (.1, .45),
    (.5, .4),
    (.9, .45),
    (.5, .66),
  ],
  Formation.f321: [
    (.5, .04),
    (.11, .22),
    (.5, .17),
    (.89, .22),
    (.32, .45),
    (.68, .49),
    (.5, .68),
  ],
  Formation.f222: [
    (.5, .04),
    (.3, .2),
    (.7, .2),
    (.3, .36),
    (.7, .4),
    (.36, .62),
    (.64, .67),
  ],
  Formation.f312: [
    (.5, .04),
    (.14, .23),
    (.5, .18),
    (.86, .23),
    (.5, .42),
    (.28, .6),
    (.72, .6),
  ],
};

/// What makes the man of the match.
const _goalPoints = .9,
    _assistPoints = .75,
    _tacklePoints = .35,
    _savePoints = .7,
    _cleanSheet = .6;

enum DeadBall { kickOff, goal, goalKick, corner, throwIn, freeKick }

enum EngineEventKind {
  shot,
  goal,
  save,
  miss,
  block,
  interception,
  corner,
  foul,
  post,
  clearance,
}

class EngineEvent {
  const EngineEvent(
    this.kind,
    this.side,
    this.player,
    this.minute,
    this.extra,
    this.tick, {
    this.assist,
    this.ownGoal = false,
    this.goalX = 0,
  });

  final EngineEventKind kind;
  final Side side;

  /// Index into [MatchEngine.players]; -1 for none.
  final int player;
  final int? assist;
  final bool ownGoal;

  /// Where a goal crossed the line, from the middle of the goal.
  final double goalX;
  final int minute;
  final int extra;

  /// Step of the half at which it happened.
  final int tick;
}

/// One player on the pitch.
class EnginePlayer {
  EnginePlayer(
    this.card,
    this.side,
    this.slot, {
    required this.ovr,
    required this.atk,
    required this.pas,
    required this.def,
    required this.style,
    required this.drain,
    this.gas = 1,
  });

  /// Null for the keeper.
  final PlayerCard? card;
  final Side side;

  /// 0 is the keeper.
  int slot;
  double ovr, atk, pas, def;
  PlayStyle style;
  double drain;

  double x = 0, y = 0, vx = 0, vy = 0, tx = 0, ty = 0;
  double think = 0, cooldown = 0, free = 0, hold = 0, decide = 0, reach = 0;
  double gas;
  bool sprint = false;

  int goals = 0, assists = 0, tackles = 0, saves = 0;
  double points = 5.7;

  String get id => card?.id ?? 'keeper-${side.name}';
  int get s => side.index;
  bool get isKeeper => slot == 0;
}

class _Dead {
  _Dead(this.kind, this.side, this.wait, this.taker);
  final DeadBall kind;
  final int side;
  double wait;
  final EnginePlayer taker;
  bool settled = false;
  bool afterGoal = false;
}

class _Ball {
  double x = _w / 2, y = _l / 2, vx = 0, vy = 0, air = 0;
  EnginePlayer? own, last, to;
  EnginePlayer? shooter;
  int? cross;
  bool forced = false;
  final tried = <EnginePlayer>{};
}

class _Shot {
  const _Shot(this.player, this.time, this.assist);
  final EnginePlayer player;
  final double time;
  final EnginePlayer? assist;
}

/// A picture of one step, for the replay.
class Frame {
  Frame(
    this.xy,
    this.ballX,
    this.ballY,
    this.inAir,
    this.owner,
    this.lastTouch,
    this.pressure,
    this.dead,
    this.deadSide,
    this.deadWait,
    this.minute,
    this.extra,
    this.score,
    this.shot,
  );

  /// x and y of every player, in [MatchEngine.players] order.
  final List<double> xy;
  final double ballX, ballY;
  final bool inAir;
  final int owner;

  /// Who of each side touched the ball last; -1 before anyone did.
  final List<int> lastTouch;

  /// -1 when the away side presses, 1 when home does.
  final double pressure;
  final DeadBall? dead;
  final int deadSide;
  final double deadWait;
  final int minute, extra;
  final List<int> score;
  final bool shot;
}

/// Everything that happened in one period, step by step.
class Recording {
  Recording(this.period, this.ids);
  final int period;

  /// Card id of every player, in [MatchEngine.players] order; the keepers
  /// are `keeper-home` and `keeper-away`.
  final List<String> ids;
  final frames = <Frame>[];
  final events = <EngineEvent>[];
}

/// The match itself: fourteen players who decide for themselves, many times a
/// second, what to do. The score comes out of the play. The same plans and the
/// same seed always give the same match.
class MatchEngine {
  MatchEngine(Map<Side, TeamPlan> plans, int seed) : _random = Random(seed) {
    _setUp(plans, const {});
    _kickOff(0);
  }

  final Random _random;
  late Map<Side, TeamPlan> plans;
  final players = <EnginePlayer>[];
  final _ball = _Ball();
  final score = [0, 0];
  final possession = [0.0, 0.0];
  final stats = {
    for (final k in _statKeys) k: [0, 0],
  };

  static const _statKeys = [
    'shots',
    'onTarget',
    'passes',
    'completed',
    'interceptions',
    'tackles',
    'corners',
    'fouls',
  ];

  /// 1 and 2 are the halves, 3 extra time.
  int period = 1;
  double _t = 0, _now = 0, _stopped = 0, pressure = 0;
  int _possessor = 0;
  _Dead? _dead;
  String? _from;
  _Shot? _lastShot;
  ({EnginePlayer to, EnginePlayer by})? _lastPass;
  ({EnginePlayer player, double x, double y})? _joy;
  Recording? _recording;
  int _tick = 0;

  double get _length => period == 3 ? halfSeconds * 2 / 3 : halfSeconds;

  // ---------------------------------------------------------------- set up

  /// Puts the teams of [plans] on the pitch. Players who were on it keep how
  /// tired they are, with a little rest; the others come fresh.
  void _setUp(Map<Side, TeamPlan> plans, Map<String, double> gas) {
    this.plans = plans;
    final keep = {for (final p in players) p.id: p};
    players.clear();
    for (final side in Side.values) {
      final plan = plans[side]!;
      final score = teamScore(plan);
      final bonus = score.chemistry + score.fit * .5;
      final keeperBoost = plan.boosts
          .where(
            (b) => b.against == null || b.against == plans[side.other]!.tactic,
          )
          .fold(0.0, (sum, b) => sum + b.score);
      final keeper = keep['keeper-${side.name}'];
      players.add(
        EnginePlayer(
          null,
          side,
          0,
          ovr: Keeper.overall + keeperBoost * 4,
          atk: 40,
          pas: 65,
          def: 74,
          style: PlayStyle.leader,
          drain: .0005,
          gas: keeper == null ? 1 : min(1, keeper.gas + .1),
        ),
      );
      for (final (i, card) in plan.lineup.indexed) {
        final off = positionPenalty(
          card.position,
          plan.formation.slots[i],
        ).toDouble();
        final before = gas[card.id] ?? keep[card.id]?.gas;
        final player = EnginePlayer(
          card,
          side,
          i + 1,
          ovr: card.overall - off + bonus,
          atk: card.atk - off + bonus,
          pas: card.pas - off + bonus,
          def: card.def - off + bonus,
          style: card.style,
          drain: card.overall > 84
              ? .0022
              : card.overall > 74
              ? .00165
              : .00083,
          gas: before == null ? 1 : min(1, before + .1),
        );
        final old = keep[card.id];
        if (old != null) {
          player
            ..goals = old.goals
            ..assists = old.assists
            ..tackles = old.tackles
            ..saves = old.saves
            ..points = old.points;
        }
        players.add(player);
      }
      if (keeper != null) {
        final now = players[players.length - 7];
        now
          ..goals = keeper.goals
          ..saves = keeper.saves
          ..points = keeper.points;
      }
    }
    for (final p in players) {
      final a = _anchors[plans[p.side]!.formation]![p.slot];
      final (x, y) = _abs(p.s, a.$1 * _w, min(.47, a.$2) * _l);
      p
        ..x = x
        ..y = y
        ..tx = x
        ..ty = y
        ..think = _r() * .6;
    }
  }

  /// The second half with the plans both made at half time.
  void secondHalf(Map<Side, TeamPlan> after) {
    final gas = {for (final p in players) p.id: p.gas};
    period = 2;
    _t = 0;
    _stopped = 0;
    _setUp(after, gas);
    _kickOff(1);
  }

  /// Half an hour more for a final that is level.
  void extraTime() {
    final gas = {for (final p in players) p.id: p.gas};
    period = 3;
    _t = 0;
    _stopped = 0;
    _setUp(plans, gas);
    _kickOff(0);
  }

  /// Plays the current period to its whistle.
  Recording play() {
    final recording = _recording = Recording(period, [
      for (final p in players) p.id,
    ]);
    _tick = 0;
    while (!_isOver()) {
      _step();
      _record();
      _tick++;
    }
    _recording = null;
    return recording;
  }

  // ----------------------------------------------------------------- helpers

  double _r() => _random.nextDouble();
  double _gs() => _r() + _r() + _r() - 1.5;
  (double, double) _abs(int s, double x, double y) =>
      s == 1 ? (_w - x, _l - y) : (x, y);
  double _d(EnginePlayer a, double x, double y) => hypot(a.x - x, a.y - y);
  double _dp(EnginePlayer a, EnginePlayer b) => hypot(a.x - b.x, a.y - b.y);

  (EnginePlayer, double) _near(
    int s,
    double x,
    double y, {
    EnginePlayer? skip,
    bool keeper = false,
  }) {
    EnginePlayer? best;
    var e = 1e9;
    for (final p in players) {
      if (p.s != s || p == skip || (!keeper && p.isKeeper)) continue;
      final z = _d(p, x, y);
      if (z < e) {
        e = z;
        best = p;
      }
    }
    return (best!, e);
  }

  (int, int) minute() {
    final base = period == 1
        ? 0
        : period == 2
        ? 45
        : 90;
    final span = period == 3 ? 30 : 45;
    final m = (_t / _length * span).ceil();
    return m <= span ? (base + max(1, m), 0) : (base + span, m - span);
  }

  void _say(
    EngineEventKind kind,
    int s,
    EnginePlayer? p, {
    EnginePlayer? assist,
    bool ownGoal = false,
    double goalX = 0,
  }) {
    final (m, x) = minute();
    _recording?.events.add(
      EngineEvent(
        kind,
        Side.values[s],
        p == null ? -1 : players.indexOf(p),
        m,
        x,
        _tick,
        assist: assist == null ? null : players.indexOf(assist),
        ownGoal: ownGoal,
        goalX: goalX,
      ),
    );
  }

  void _count(String key, int s) => stats[key]![s]++;

  double _extra() => min(3.2, .4 + _stopped * .13);

  /// The whistle waits for an attack, a shot or a corner, but not for ever.
  bool _isOver() {
    final x = _t - _length - _extra();
    if (x < 0) return false;
    final dead = _dead;
    if (x > 3 && dead?.kind != DeadBall.goal) return true;
    if (dead != null)
      return !(dead.kind == DeadBall.corner ||
          dead.kind == DeadBall.freeKick ||
          dead.kind == DeadBall.goal);
    if (_ball.shooter != null || _ball.cross != null) return false;
    return _abs(_possessor, _ball.x, _ball.y).$2 < _l * .6;
  }

  void _kickOff(int s) => _set(DeadBall.kickOff, s, _w / 2, _l / 2, .9);

  void _set(DeadBall kind, int s, double x, double y, double wait) {
    final b = _ball
      ..own = null
      ..shooter = null
      ..to = null
      ..cross = null
      ..vx = 0
      ..vy = 0
      ..x = x
      ..y = y;
    final taker = kind == DeadBall.goalKick
        ? players.firstWhere((p) => p.s == s && p.isKeeper)
        : _near(s, b.x, b.y).$1;
    _possessor = s;
    _dead = _Dead(kind, s, wait, taker);
    for (final p in players) {
      p.think = 0;
    }
  }

  double _speed(EnginePlayer p) =>
      (5.6 + (p.style == PlayStyle.fast ? .9 : 0) + (p.ovr - 75) * .035) *
      (.82 + .18 * p.gas) *
      (_dead?.kind == DeadBall.kickOff ? 1.35 : 1);

  double _threat(int s, double x, double y) {
    final (rx, ry) = _abs(s, x, y);
    final d = hypot(rx - _w / 2, _l - ry);
    return .02 + 1.2 * exp(-d / 12) + .5 * ry / _l;
  }

  /// How much room there is along a pass from [a] to (x, y): how far the
  /// nearest opponent would still be from it.
  double _lane(double ax, double ay, double x, double y, int s, double speed) {
    var m = 9.0;
    final dx = x - ax, dy = y - ay, len = hypot(dx, dy);
    final d = len == 0 ? 1.0 : len;
    for (final o in players) {
      if (o.s == s) continue;
      final u = ((o.x - ax) * dx + (o.y - ay) * dy) / d;
      if (u < .6 || u > d + 1.5) continue;
      final c = min(u, d), px = ax + dx / d * c, py = ay + dy / d * c;
      final g = hypot(o.x - px, o.y - py) - c / speed * 4.2;
      if (g < m) m = g;
    }
    return m;
  }

  TeamPlan _plan(int s) => plans[Side.values[s]]!;
  Tactic _tactic(int s) => _plan(s).tactic;

  // -------------------------------------------------------------------- step

  void _step() {
    final b = _ball;
    final dead = _dead;
    final slow =
        dead != null &&
        (dead.kind == DeadBall.goal ||
            (dead.kind == DeadBall.kickOff && dead.afterGoal));
    _t += slow ? step * .25 : step;
    _now += step;
    if (dead != null) {
      dead.wait -= step;
      _stopped += step;
      if (dead.kind == DeadBall.goal) {
        if (dead.wait <= 0) {
          _set(DeadBall.kickOff, dead.side, _w / 2, _l / 2, .4);
          _dead!.afterGoal = true;
        }
      } else {
        dead.taker
          ..tx = b.x
          ..ty = b.y
          ..sprint = true
          ..think = .2;
      }
      final e = _dead!;
      if (e.kind == DeadBall.kickOff &&
          !e.settled &&
          e.wait <= 0 &&
          (e.wait < -5 ||
              (_d(e.taker, b.x, b.y) < 1.4 &&
                  players.every((p) => _abs(p.s, p.x, p.y).$2 < _l / 2 + 1)))) {
        e
          ..settled = true
          ..wait = .9;
      }
      if (e.kind != DeadBall.goal &&
          e.wait <= 0 &&
          _d(e.taker, b.x, b.y) < (e.wait < -.5 ? 2.4 : 1.2) &&
          (e.kind != DeadBall.kickOff || e.settled)) {
        b
          ..own = e.taker
          ..last = e.taker;
        e.taker
          ..think = .05
          ..free = .9;
        _from = e.kind.name;
        _dead = null;
      }
    }
    final own = b.own;
    if (own != null) {
      _possessor = own.s;
      possession[own.s] += step;
    }
    if (_dead == null)
      pressure +=
          ((b.y / _l - .5) * 1.5 + (_possessor == 1 ? -.3 : .3) - pressure) *
          step /
          4;
    for (final p in players) {
      p
        ..cooldown = max(0, p.cooldown - step)
        ..free = max(0, p.free - step)
        ..think -= step;
      if (p.think <= 0) {
        p.think = .35 + _r() * .4;
        if (p != own) _offBall(p);
      }
    }
    if (_dead == null) _chase();
    if (own != null && _dead == null) {
      own
        ..hold += step
        ..decide -= step;
      if (own.decide <= 0) {
        own.decide = .18 + _r() * .12;
        _onBall(own);
      }
    }
    for (final p in players) {
      final dx = p.tx - p.x, dy = p.ty - p.y, d = hypot(dx, dy);
      final run = p.sprint || p == b.own
          ? 1.0
          : d > 6
          ? .92
          : .68;
      final top = _speed(p) * run * (p == b.own ? .86 : 1);
      final v = min(top, d * 2.6);
      var ax = d > .05 ? dx / d * v : 0.0, ay = d > .05 ? dy / d * v : 0.0;
      for (final q in players) {
        if (q == p) continue;
        final z = _dp(p, q);
        if (z < 1.5 && z > .01) {
          final k = (1.5 - z) * (q.s == p.s ? 2.6 : 1);
          ax += (p.x - q.x) / z * k;
          ay += (p.y - q.y) / z * k;
        }
      }
      final c = 7 * step / max(7 * step, hypot(ax - p.vx, ay - p.vy) / 1.4);
      p
        ..vx += (ax - p.vx) * c
        ..vy += (ay - p.vy) * c
        ..x = (p.x + p.vx * step).clamp(-.6, _w + .6)
        ..y = (p.y + p.vy * step).clamp(0, _l)
        ..gas = max(
          .3,
          p.gas -
              hypot(p.vx, p.vy) *
                  step *
                  p.drain *
                  (_tactic(p.s) == Tactic.press ? 1.3 : 1),
        );
    }
    final holder = b.own;
    if (holder != null) {
      final v = hypot(holder.vx, holder.vy);
      final fx = v > .8 ? holder.vx / v : 0.0,
          fy = v > .8 ? holder.vy / v : (holder.s == 1 ? -1.0 : 1.0);
      b
        ..x += (holder.x + fx * .75 - b.x) * .5
        ..y += (holder.y + fy * .75 - b.y) * .5;
      _tackle(holder);
    } else if (_dead == null) {
      _loose();
    }
    if (_dead == null) _bounds();
  }

  void _record() {
    final b = _ball;
    final dead = _dead;
    final (m, x) = minute();
    int last(int s) {
      final p = b.own?.s == s ? b.own : (b.last?.s == s ? b.last : null);
      return p == null ? -1 : players.indexOf(p);
    }

    _recording!.frames.add(
      Frame(
        [
          for (final p in players) ...[p.x, p.y],
        ],
        b.x,
        b.y,
        b.air > 0,
        b.own == null ? -1 : players.indexOf(b.own!),
        [last(0), last(1)],
        pressure,
        dead?.kind,
        dead?.side ?? _possessor,
        dead?.wait ?? 0,
        m,
        x,
        [...score],
        b.shooter != null,
      ),
    );
  }

  // ---------------------------------------------------------------- off ball

  void _offBall(EnginePlayer p) {
    final b = _ball, plan = _plan(p.s), attacking = _possessor == p.s;
    final a = _anchors[plan.formation]![p.slot];
    final (bx, by) = _abs(p.s, b.x, b.y);
    p.sprint = false;
    if (p.isKeeper) {
      final d = min(5.0, 1 + by * .05), k = (bx - _w / 2) / max(6.0, by);
      final (x, y) = _abs(p.s, _w / 2 + k * d * 1.1, d);
      p
        ..tx = x
        ..ty = y;
      return;
    }
    final push = plan.isAllOut ? .07 : 0.0;
    final line = plan.tactic == Tactic.press
        ? .04
        : plan.tactic == Tactic.counter
        ? -.02
        : 0.0;
    var hx = a.$1 * _w + (bx - _w / 2) * (attacking ? .22 : .42);
    var hy =
        (a.$2 * _l +
                (by - _l * .42) * (attacking ? .62 : .55) +
                (attacking ? .07 + push : line + push * 3.4) * _l)
            .clamp(5.0, _l - 4);
    final dead = _dead;
    if (dead?.kind == DeadBall.corner) {
      final ours = dead!.side == p.s;
      if (ours && p.slot > 2) {
        hx = _w / 2 + (p.slot - 4.5) * 4 + _gs() * 2;
        hy = _l - 5 - _r() * 7;
      } else if (!ours) {
        hx = _w / 2 + (p.slot - 3.5) * 3 + _gs();
        hy = 3 + _r() * 7;
      }
    }
    final joy = _joy;
    if (dead?.kind == DeadBall.goal && dead!.side != p.s && joy != null) {
      final n = p == joy.player ? 0.0 : 1.6 + p.slot * .25, u = p.slot * 1.05;
      p
        ..tx = joy.x + cos(u) * n
        ..ty = joy.y + sin(u) * n
        ..sprint = true;
      return;
    }
    if (dead?.kind == DeadBall.kickOff || dead?.kind == DeadBall.goal) {
      hx = a.$1 * _w;
      hy = min(a.$2 * _l, _l / 2 - 1.5);
      p.sprint = true;
      if (dead!.side != p.s && hypot(hx - _w / 2, hy - _l / 2) < 6)
        hy = _l / 2 - 7;
    } else if (attacking) {
      var best = -9.0;
      var spot = (hx, hy);
      for (var n = 0; n < 7; n++) {
        final r = n == 0 ? 0.0 : 3 + _r() * 6, u = _r() * 6.283;
        final x = (hx + cos(u) * r).clamp(1.5, _w - 1.5),
            y = (hy + sin(u) * r).clamp(3.0, _l - 3);
        final (ax, ay) = _abs(p.s, x, y);
        final o = _near(1 - p.s, ax, ay, keeper: true).$2,
            m = _near(p.s, ax, ay, skip: p).$2;
        final c = b.own != null ? _lane(b.x, b.y, ax, ay, p.s, 13) : 1.0;
        final v =
            min(o, 6) * .22 +
            min(m, 7) * .16 +
            c.clamp(-1, 2) * .35 +
            y / _l * 1.1 -
            r * .05;
        if (v > best) {
          best = v;
          spot = (x, y);
        }
      }
      (hx, hy) = spot;
      if (p.slot >= 3 &&
          b.own?.s == p.s &&
          _r() <
              (plan.tactic == Tactic.counter ? .5 : .16) +
                  (p.style == PlayStyle.fast ? .1 : 0)) {
        hy = min(_l - 4, hy + 9);
        p.sprint = true;
      }
    } else {
      (double, double)? mark;
      var e = 1e9;
      for (final o in players) {
        if (o.s == p.s || o.isKeeper) continue;
        final (ox, oy) = _abs(p.s, o.x, o.y);
        final z = hypot(ox - hx, (oy - hy) * .9);
        if (z < e) {
          e = z;
          mark = (ox, oy);
        }
      }
      if (mark != null && e < 11) {
        final w = .35 + .4 * (p.def - 60) / 30;
        final gx = mark.$1 + (_w / 2 - mark.$1) * .16,
            gy = max(3.0, mark.$2 - 2.2);
        hx += (gx - hx) * w;
        hy += (gy - hy) * w;
      }
      p.sprint = by < _l * .35;
    }
    final (x, y) = _abs(p.s, hx + _gs() * .7, hy + _gs() * .7);
    p
      ..tx = x
      ..ty = y;
  }

  void _chase() {
    final b = _ball;
    final holder = b.own;
    if (holder != null) {
      final s = 1 - holder.s, tactic = _tactic(s);
      final n = tactic == Tactic.press ? 2 : 1;
      final oy = _abs(s, holder.x, holder.y).$2;
      final near =
          players
              .where((p) => p.s == s && !p.isKeeper && p.cooldown < .5)
              .toList()
            ..sort((p, q) => _dp(p, holder).compareTo(_dp(q, holder)));
      final late = holder.hold > 1.6 ? 1 : 0;
      for (var k = 0; k < n + late && k < near.length; k++) {
        if (k > 0 && oy >= _l * (tactic == Tactic.press ? .5 : .5)) continue;
        final p = near[k];
        final (gx, gy) = _abs(s, _w / 2, 0);
        final z = k > 0 ? 1.9 : .5, d = hypot(gx - holder.x, gy - holder.y);
        final dd = d == 0 ? 1.0 : d;
        p
          ..tx = holder.x + (gx - holder.x) / dd * z + holder.vx * .25
          ..ty = holder.y + (gy - holder.y) / dd * z + holder.vy * .25
          ..sprint = true
          ..think = max(p.think, .1);
      }
    } else if (b.shooter == null) {
      for (var s = 0; s < 2; s++) {
        EnginePlayer? best;
        var e = 1e9;
        for (final p in players) {
          if (p.s != s || p.cooldown > 0) continue;
          if (p.isKeeper && _abs(s, b.x, b.y).$2 > 11) continue;
          var t = 0.0;
          for (; t < 2.4; t += .15) {
            final k = (1 - exp(-.9 * t)) / .9;
            if (hypot(b.x + b.vx * k - p.x, b.y + b.vy * k - p.y) <
                _speed(p) * t + .6)
              break;
          }
          if (p == b.to) t -= .25;
          if (t < e) {
            e = t;
            best = p..reach = (1 - exp(-.9 * t)) / .9;
          }
        }
        if (best != null) {
          best
            ..tx = b.x + b.vx * best.reach
            ..ty = b.y + b.vy * best.reach
            ..sprint = true
            ..think = .1;
        }
      }
    }
  }

  // ----------------------------------------------------------------- on ball

  void _onBall(EnginePlayer o) {
    final b = _ball, plan = _plan(o.s);
    final (x, y) = _abs(o.s, o.x, o.y);
    final toGoal = hypot(x - _w / 2, _l - y);
    final (rival, gap) = _near(1 - o.s, o.x, o.y, keeper: true);
    final pressed = max(0.0, 1 - gap / 3.2);
    if (!o.isKeeper && toGoal < 19 && _from == null) {
      final angle = atan2(
        _gw * 2 * (_l - y),
        max(.1, (x - _w / 2) * (x - _w / 2) + (_l - y) * (_l - y) - _gw * _gw),
      );
      final (gx, gy) = _abs(o.s, _w / 2, _l);
      final clear = _lane(o.x, o.y, gx, gy, o.s, 24);
      final q = angle.abs() * (clear > -.4 ? 1 : .45) * (1 - .35 * pressed);
      if (q * (.75 + .5 * (o.atk - 60) / 30) >
          (.02 + _r() * .17) * (toGoal < 8 ? .6 : 1)) {
        _shoot(o, pressed);
        return;
      }
    }
    if (_from == DeadBall.corner.name) {
      final (gx, gy) = (_w / 2, o.s == 1 ? 0.0 : _l);
      final inBox = players
          .where(
            (m) => m.s == o.s && m != o && !m.isKeeper && _d(m, gx, gy) < 13,
          )
          .toList();
      if (inBox.isNotEmpty && _r() < .85) {
        inBox.sort(
          (m, n) => (n.atk + n.def * .2).compareTo(m.atk + m.def * .2),
        );
        final m = inBox.first, d = _dp(m, o);
        _pass(o, m, m.x, m.y, min(19, 11 + d * .35), d);
        b
          ..cross = o.s
          ..air = .45 * d / 14;
        return;
      }
    }
    var best = -9.0;
    (EnginePlayer, double, double, double, double)? pick;
    for (final m in players) {
      if (m.s != o.s || m == o) continue;
      final d = _dp(m, o);
      if (d < 3.5 || d > (_from == DeadBall.goalKick.name ? 40 : 27)) continue;
      final speed = min(17.0, 8.5 + d * .42), t = d / speed;
      final px = (m.x + m.vx * t * .8).clamp(1.0, _w - 1),
          py = (m.y + m.vy * t * .8).clamp(1.0, _l - 1);
      final room = _lane(o.x, o.y, px, py, o.s, speed);
      final p = 1 / (1 + exp(-(room + .5) * 1.5)) * (1 - d * .008);
      final marked = _near(1 - o.s, m.x, m.y, keeper: true).$2;
      final gain = _threat(o.s, px, py) * (.75 + .25 * min(1, marked / 4)),
          loss = _threat(1 - o.s, px, py);
      final keepBall = plan.tactic == Tactic.possession;
      var u =
          p * (gain + (keepBall ? .05 : .02)) -
          (1 - p) * (loss + (keepBall ? .1 : .05)) +
          pressed * .06 +
          (m.isKeeper ? -.06 : 0) +
          (plan.tactic == Tactic.counter && _abs(o.s, px, py).$2 > y + 6
              ? .06
              : 0);
      u += _gs() * (100 - o.pas) * .0011;
      if (u > best) {
        best = u;
        pick = (m, px, py, speed, d);
      }
    }
    if (!o.isKeeper &&
        y < _l * .36 &&
        pressed > .3 &&
        best < .03 &&
        _from == null) {
      _release(o);
      final side = x < _w / 2 ? -1 : 1;
      final (ax, ay) = _abs(o.s, x + side * (6 + _r() * 10), y + 22);
      final d = hypot(ax - b.x, ay - b.y);
      b
        ..vx = (ax - b.x) / d * 17
        ..vy = (ay - b.y) / d * 17
        ..to = null
        ..tried.clear();
      _say(EngineEventKind.clearance, o.s, o);
      return;
    }
    var (fx, fy) = _abs(
      o.s,
      _w / 2 + (x - _w / 2) * (y > _l - 16 ? .3 : .85),
      min(_l - 2, y + 6),
    );
    if (gap < 4.5) {
      final a = o.x - rival.x, c = o.y - rival.y, z = hypot(a, c);
      final zz = z == 0 ? 1.0 : z;
      fx += a / zz * 3.2;
      fy += c / zz * 1.8;
    }
    final keep = 1 - pressed * (.75 - .5 * (o.atk - 60) / 30);
    final dribble =
        keep * (_threat(o.s, fx, fy) + .018) -
        (1 - keep) * .12 +
        (o.style == PlayStyle.technical ? .012 : 0) -
        o.hold * .022;
    if (_from != null || (best > dribble && (o.hold > .35 || pressed > .5))) {
      if (pick != null) {
        _pass(o, pick.$1, pick.$2, pick.$3, pick.$4, pick.$5);
        return;
      }
    }
    o
      ..tx = fx.clamp(.8, _w - .8)
      ..ty = fy.clamp(.8, _l - .8)
      ..sprint = true;
  }

  void _release(EnginePlayer o) {
    _ball
      ..own = null
      ..last = o;
    o
      ..hold = 0
      ..cooldown = .45;
    _from = null;
  }

  void _pass(
    EnginePlayer o,
    EnginePlayer m,
    double x,
    double y,
    double speed,
    double d,
  ) {
    final b = _ball;
    _release(o);
    final e =
        _gs() *
        max(6.0, 78 + (78 - o.pas) * 1.65 - 50) *
        .0068 *
        (1 + d * .012);
    final a = atan2(y - b.y, x - b.x) + e, v = speed * (1 + _gs() * .1) + 2.2;
    b
      ..vx = cos(a) * v
      ..vy = sin(a) * v
      ..to = m
      ..tried.clear();
    _count('passes', o.s);
  }

  void _shoot(EnginePlayer o, double pressed) {
    final b = _ball;
    _release(o);
    final gy = o.s == 1 ? 0.0 : _l, side = _r() < .5 ? -1 : 1;
    final dist = hypot(_w / 2 - b.x, (gy - b.y).abs());
    final err =
        _gs() *
        max(9.0, 28 + (84 - o.atk) * 1.5) *
        .05 *
        (.35 + dist / 15) *
        (1 + .5 * pressed);
    final gx = _w / 2 + side * _gw * .72 + err, v = 21 + (o.atk - 70) * .12;
    final a = atan2(gy - b.y, gx - b.x);
    b
      ..vx = cos(a) * v
      ..vy = sin(a) * v
      ..to = null
      ..shooter = o
      ..tried.clear();
    final pass = _lastPass;
    _lastShot = _Shot(o, _now, pass != null && pass.to == o ? pass.by : null);
    o.points += .08;
    _count('shots', o.s);
    _say(EngineEventKind.shot, o.s, o);
  }

  void _tackle(EnginePlayer o) {
    if (o.free > 0) return;
    for (final p in players) {
      if (p.s == o.s || p.cooldown > 0 || _dp(p, o) >= 1.45) continue;
      final skill =
          p.def * (.9 + .1 * p.gas) +
          (p.style == PlayStyle.physical ? 3 : 0) -
          (o.atk * .5 + o.pas * .5) * (.9 + .1 * o.gas);
      final chance = (p.isKeeper ? 3 : 1.5) * exp(skill * .0525) * step;
      if (_r() < chance) {
        final b = _ball;
        if (_r() < .09 && !p.isKeeper && _abs(o.s, o.x, o.y).$2 < _l - 12) {
          _count('fouls', p.s);
          _say(EngineEventKind.foul, p.s, p);
          _set(DeadBall.freeKick, o.s, o.x, o.y, .9);
          return;
        }
        _count('tackles', p.s);
        p
          ..tackles += 1
          ..points += _tacklePoints;
        o
          ..cooldown = .9
          ..hold = 0;
        b.last = p;
        if (_r() < .6) {
          _take(p);
        } else {
          b.own = null;
          final a = _r() * 6.283, k = 5 + _r() * 7;
          final edge = b.x < 6
              ? -1
              : b.x > _w - 6
              ? 1
              : 0;
          b
            ..vx = cos(a) * k + edge * 7
            ..vy = sin(a) * k
            ..to = null
            ..tried.clear();
        }
        return;
      }
      if (_r() < .5 * step * exp(-skill * .0525)) p.cooldown = .8;
    }
  }

  void _take(EnginePlayer p) {
    final b = _ball, from = b.last;
    if (from != null && from.s == p.s) {
      if (from != p) {
        _lastPass = (to: p, by: from);
        from.points += .03;
      }
    } else {
      _lastPass = null;
      if (b.shooter == null && !p.isKeeper) {
        p
          ..tackles += 1
          ..points += _tacklePoints;
      }
      if (from != null && b.shooter == null) from.points -= .05;
    }
    final cross = b.cross;
    b.cross = null;
    if (cross == p.s &&
        !p.isKeeper &&
        _d(p, _w / 2, p.s == 1 ? 0 : _l) < 13 &&
        _r() < .75) {
      b
        ..own = p
        ..last = p;
      _from = null;
      _shoot(p, .35);
      return;
    }
    b
      ..own = p
      ..last = p
      ..shooter = null
      ..to = null;
    p
      ..hold = 0
      ..decide = .12
      ..think = .3
      ..free = .25;
    for (final q in players) {
      if (q != p && _r() < .6) q.think = min(q.think, .15);
    }
  }

  void _loose() {
    final b = _ball;
    if (b.air > 0) b.air -= step;
    final k = exp(-(b.shooter != null ? .25 : .9) * step);
    final px = b.x, py = b.y;
    b
      ..x += b.vx * step
      ..y += b.vy * step
      ..vx *= k
      ..vy *= k;
    final v = hypot(b.vx, b.vy), seg = v * step == 0 ? 1e-6 : v * step;
    if (b.shooter == null && v < 6) b.tried.clear();
    final near = [
      for (final p in players)
        (
          () {
            final u =
                (((p.x - px) * (b.x - px) + (p.y - py) * (b.y - py)) /
                        (seg * seg))
                    .clamp(0.0, 1.0);
            return hypot(p.x - px - (b.x - px) * u, p.y - py - (b.y - py) * u);
          }(),
          p,
        ),
    ]..sort((a, z) => a.$1.compareTo(z.$1));
    for (final (z, p) in near) {
      if (p.cooldown > 0 ||
          z > (p.isKeeper ? 2.1 : 1) ||
          (b.air > 0 && !p.isKeeper))
        continue;
      final shooter = b.shooter;
      if (shooter != null) {
        if (p.s == shooter.s || b.tried.contains(p)) continue;
        if (!p.isKeeper) {
          if (z < .75) {
            b.tried.add(p);
            if (_r() < .3 + (p.def - 70) * .008) {
              final a = atan2(b.vy, b.vx) + _gs() * 1.4;
              b
                ..vx = cos(a) * 13
                ..vy = sin(a) * 13
                ..last = p
                ..shooter = null;
              _say(EngineEventKind.block, p.s, p);
              return;
            }
          }
          continue;
        }
        b.tried.add(p);
        _count('onTarget', shooter.s);
        shooter.points += .15;
        final ds = _dp(shooter, p);
        final q =
            .77 -
            z * .15 +
            min(.16, ds * .011) -
            (shooter.atk - 84) * .018 +
            (p.ovr - 74) * .012;
        if (_r() < q) {
          _say(EngineEventKind.save, p.s, p);
          p
            ..saves += 1
            ..points += _savePoints;
          if (_r() < .35) {
            _take(p);
          } else {
            final side = b.x < _w / 2 ? -1 : 1, back = p.s == 1 ? 1 : -1;
            b
              ..vx = side * (9 + _r() * 6)
              ..vy = back * (1.5 + _r() * 5)
              ..last = p
              ..shooter = null;
            p.cooldown = .5;
          }
          return;
        }
        continue;
      }
      if (b.tried.contains(p)) continue;
      final mine = b.last?.s == p.s;
      var q = mine
          ? 1 - max(0, v - 9) * .02 * (1 - (p.pas - 60) / 60)
          : min(1.0, .45 + (p.def - 74) * .018 + max(0, 9 - v) * .09);
      if (p.isKeeper) q = max(q, .92);
      if (_r() < q) {
        if (b.to != null || mine) {
          if (mine && b.last != p) {
            _count('completed', p.s);
          } else if (!mine && b.to != null) {
            _count('interceptions', p.s);
            _say(EngineEventKind.interception, p.s, p);
          }
        }
        _take(p);
        return;
      }
      b.tried.add(p);
      if (!mine && v > 6) {
        final a = atan2(b.vy, b.vx) + _gs() * 1.1;
        b
          ..vx = cos(a) * v * .8
          ..vy = sin(a) * v * .8
          ..last = p
          ..to = null;
      }
    }
  }

  void _bounds() {
    final b = _ball;
    if (b.y < 0 || b.y > _l) {
      final s = b.y > _l ? 0 : 1, off = (b.x - _w / 2).abs();
      final shooter = b.shooter;
      if (shooter != null &&
          !b.forced &&
          ((off - _gw).abs() < .2 || (off < _gw && _r() < .035))) {
        _say(EngineEventKind.post, shooter.s, shooter);
        b
          ..y = s == 1 ? .3 : _l - .3
          ..vy = (s == 1 ? 1 : -1) * (6 + _r() * 6)
          ..vx = b.vx * .4 + _gs() * 8
          ..last = shooter
          ..shooter = null
          ..to = null
          ..tried.clear();
        return;
      }
      if (off < _gw && b.own == null) {
        _goal(s);
        return;
      }
      final last = b.last?.s ?? s;
      if (shooter != null) _say(EngineEventKind.miss, s, shooter);
      if (last == s) {
        final (x, y) = _abs(1 - s, _w / 2, 4);
        _set(DeadBall.goalKick, 1 - s, x, y, .9);
      } else {
        _count('corners', s);
        _say(EngineEventKind.corner, s, null);
        _set(
          DeadBall.corner,
          s,
          b.x < _w / 2 ? .4 : _w - .4,
          s == 1 ? .4 : _l - .4,
          1.9,
        );
      }
    } else if (b.x < 0 || b.x > _w) {
      final s = b.last == null ? 0 : 1 - b.last!.s;
      _set(
        DeadBall.throwIn,
        s,
        b.x < 0 ? .2 : _w - .2,
        b.y.clamp(1.0, _l - 1),
        .55,
      );
    }
  }

  void _goal(int s) {
    final b = _ball;
    final shot = _lastShot;
    final recent = shot != null && shot.player.s == s && _now - shot.time < 2.2
        ? shot
        : null;
    final scorer = b.shooter ?? recent?.player ?? b.last ?? players.first;
    final ownGoal = scorer.s != s;
    final assist = !ownGoal && recent != null && recent.player == scorer
        ? recent.assist
        : null;
    score[s]++;
    if (ownGoal) {
      scorer.points -= 1;
    } else {
      scorer
        ..goals += 1
        ..points += _goalPoints;
    }
    if (assist != null) {
      assist
        ..assists += 1
        ..points += _assistPoints;
    }
    final gx = (b.x - _w / 2).clamp(.35 - _gw, _gw - .35);
    _say(
      EngineEventKind.goal,
      s,
      scorer,
      assist: assist,
      ownGoal: ownGoal,
      goalX: gx,
    );
    final joy = ownGoal ? _near(s, b.x, b.y).$1 : scorer;
    final side = joy.x < _w / 2 ? -1 : 1;
    _joy = (
      player: joy,
      x: (joy.x + side * 7).clamp(2.5, _w - 2.5),
      y: (joy.y + (s == 1 ? -4 : 4)).clamp(2.5, _l - 2.5),
    );
    b
      ..own = null
      ..shooter = null
      ..cross = null
      ..forced = false
      ..vx = 0
      ..vy = 0
      ..x = _w / 2 + gx
      ..y = s == 1 ? -1.5 : _l + 1.5;
    _dead = _Dead(DeadBall.goal, 1 - s, 2.6, players.first);
    for (final p in players) {
      p.think = 0;
    }
  }

  // -------------------------------------------------------------- after it

  /// Best player of the match, with the rating shown for him.
  ({EnginePlayer player, double rating}) best() {
    final winner = score[0] == score[1] ? -1 : (score[0] > score[1] ? 0 : 1);
    EnginePlayer? top;
    var e = -9.0;
    for (final p in players) {
      final z =
          p.points +
          (p.s == winner ? .35 : 0) +
          (p.slot < 3 && score[1 - p.s] == 0 ? _cleanSheet : 0);
      if (z > e) {
        e = z;
        top = p;
      }
    }
    return (player: top!, rating: min(10, e));
  }

  /// Strength left in each card, 0 to 1.
  Map<String, double> strength() => {
    for (final p in players)
      if (p.card != null) p.card!.id: p.gas,
  };

  /// Five kicks each, ending early once decided, then sudden death.
  List<(Side, String, bool)> shootout() {
    final takers = {
      for (final side in Side.values)
        side: [...plans[side]!.lineup]..sort((a, b) => b.atk.compareTo(a.atk)),
    };
    final first = Side.values[_random.nextInt(2)];
    final scored = {Side.home: 0, Side.away: 0},
        taken = {Side.home: 0, Side.away: 0};
    final kicks = <(Side, String, bool)>[];
    bool decided() {
      final lead = scored[first]! - scored[first.other]!;
      if (taken[first]! >= 5 && taken[first] == taken[first.other])
        return lead != 0;
      if (taken[first]! > 5) return false;
      return lead > 5 - taken[first.other]! || -lead > 5 - taken[first]!;
    }

    while (!decided()) {
      final side = taken[first] == taken[first.other] ? first : first.other;
      final taker = takers[side]![taken[side]! % takers[side]!.length];
      final isGoal = _r() < penaltyChance(taker, plans[side.other]!);
      kicks.add((side, taker.id, isGoal));
      taken[side] = taken[side]! + 1;
      if (isGoal) scored[side] = scored[side]! + 1;
    }
    return kicks;
  }

  /// Chance that [taker] scores against a keeper with [keeper]'s boosts.
  static double penaltyChance(PlayerCard taker, TeamPlan keeper) {
    final saves = keeper.boosts.fold(0.0, (sum, b) => sum + b.penaltySave);
    return (0.75 + (taker.atk - 75) * 0.004 - saves).clamp(0.5, 0.92);
  }
}
