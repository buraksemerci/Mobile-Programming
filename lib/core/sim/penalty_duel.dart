import 'dart:math';

import '../models/player_card.dart';
import '../models/side.dart';
import '../models/team_plan.dart';
import 'match_result.dart';

/// The six parts of the goal, as the taker sees them.
enum PenaltyZone {
  lowLeft,
  lowMiddle,
  lowRight,
  highLeft,
  highMiddle,
  highRight;

  static PenaltyZone at(int x, {required bool isHigh}) =>
      values[x + 1 + (isHigh ? 3 : 0)];

  /// -1 left, 0 middle, 1 right.
  int get x => index % 3 - 1;
  bool get isHigh => index > 2;

  /// The same place seen from the goal line.
  PenaltyZone get mirrored => at(-x, isHigh: isHigh);
}

/// Whether a shoot-out has a winner: five kicks each, ending early once it is
/// decided, then sudden death. [first] is the side that started.
bool isShootoutDecided(
  Side first,
  Map<Side, int> scored,
  Map<Side, int> taken,
) {
  final lead = scored[first]! - scored[first.other]!;
  if (taken[first]! >= 5 && taken[first] == taken[first.other]) {
    return lead != 0;
  }
  if (taken[first]! > 5) return false;
  return lead > 5 - taken[first.other]! || -lead > 5 - taken[first]!;
}

/// A shoot-out played by hand: for every kick the taker picks where he shoots
/// and the keeper where he dives, and neither knows of the other. The same
/// [seed] and choices give the same kicks on every phone.
class PenaltyDuel {
  PenaltyDuel(this.plans, this.seed)
    : first = Side.values[Random(seed).nextInt(2)],
      _takers = {
        for (final side in Side.values)
          side: [...plans[side]!.lineup]
            ..sort((a, b) => b.atk.compareTo(a.atk)),
      };

  final Map<Side, TeamPlan> plans;
  final int seed;
  final Side first;
  final Map<Side, List<PlayerCard>> _takers;
  final _kicks = <PenaltyKick>[];

  List<PenaltyKick> get kicks => List.unmodifiable(_kicks);

  Map<Side, int> get _scored => {
    for (final side in Side.values)
      side: _kicks.where((k) => k.side == side && k.scored).length,
  };
  Map<Side, int> get _taken => {
    for (final side in Side.values)
      side: _kicks.where((k) => k.side == side).length,
  };

  /// Who takes the next kick.
  Side get side => _kicks.length.isEven ? first : first.other;
  PlayerCard get taker {
    final all = _takers[side]!;
    return all[_kicks.length ~/ 2 % all.length];
  }

  bool get isOver => isShootoutDecided(first, _scored, _taken);

  Side? get winner {
    if (!isOver) return null;
    return _scored[Side.home]! > _scored[Side.away]! ? Side.home : Side.away;
  }

  /// Whether the next kick can end the series.
  bool get isDecisive {
    if (isOver) return false;
    final taken = _taken..update(side, (n) => n + 1);
    return isShootoutDecided(first, _scored, taken) ||
        isShootoutDecided(first, _scored..update(side, (n) => n + 1), taken);
  }

  PenaltyKick play({required PenaltyZone shot, required PenaltyZone dive}) {
    final random = Random((seed + 7919 * (_kicks.length + 1)) & 0x7fffffff);
    final isWide = random.nextDouble() < wideChance(taker, shot);
    final isSaved =
        random.nextDouble() < saveChance(taker, plans[side.other]!, shot, dive);
    final kick = PenaltyKick(
      side,
      taker.id,
      scored: !isWide && !isSaved,
      shot: shot,
      dive: dive,
      isWide: isWide,
    );
    _kicks.add(kick);
    return kick;
  }

  /// The corners are hard to reach and easy to miss, more so for a defender.
  static double wideChance(PlayerCard taker, PenaltyZone shot) {
    if (shot == PenaltyZone.lowMiddle) return 0;
    final risk = shot.isHigh ? (shot.x == 0 ? .05 : .09) : .03;
    return (risk + (75 - taker.atk) * .002).clamp(.01, .16);
  }

  /// Chance that a shot on target is held. The boosts of [keeper] help him on
  /// the right side of the goal.
  static double saveChance(
    PlayerCard taker,
    TeamPlan keeper,
    PenaltyZone shot,
    PenaltyZone dive,
  ) {
    if (shot.x != dive.x) return 0;
    final help =
        keeper.boosts.fold(0.0, (sum, boost) => sum + boost.penaltySave) -
        (taker.atk - 75) * .004;
    return shot == dive
        ? (.9 + help).clamp(.75, 1)
        : (.35 + 2 * help).clamp(.15, .7);
  }
}

/// How the bot shoots and dives: it likes the low corners, and now and then
/// it expects what the player did the last time.
class PenaltyBot {
  PenaltyBot(this._random);

  final Random _random;
  PenaltyZone? _lastShot;

  PenaltyZone shoot() => _pick(const [27, 9, 27, 14, 9, 14]);

  PenaltyZone dive() {
    final last = _lastShot;
    if (last != null && _random.nextInt(100) < 25) return last;
    return _pick(const [25, 12, 25, 14, 10, 14]);
  }

  /// Its choice against [zone] of the player, which it only sees afterwards.
  PenaltyZone answer(PenaltyZone zone, {required bool isMyShot}) {
    if (!isMyShot) return shoot();
    final answer = dive();
    _lastShot = zone;
    return answer;
  }

  PenaltyZone _pick(List<int> weights) {
    var left = _random.nextInt(weights.fold(0, (a, b) => a + b));
    for (final (i, weight) in weights.indexed) {
      if ((left -= weight) < 0) return PenaltyZone.values[i];
    }
    return PenaltyZone.values.last;
  }
}
