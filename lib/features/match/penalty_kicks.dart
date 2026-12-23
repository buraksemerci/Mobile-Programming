import '../../core/sim/match_result.dart';

/// How one kick of the shoot-out looks. The engine only says who takes it and
/// whether it goes in; the corner follows from that, the same on both phones.
class PenaltyKickPlan {
  const PenaltyKickPlan({
    required this.ballX,
    required this.ballY,
    required this.keeperX,
    required this.keeperY,
  });

  /// [number] counts all kicks from 0.
  factory PenaltyKickPlan.of(PenaltyKick kick, int number) {
    // Not hashCode: that differs between a phone and a browser.
    final mix = kick.playerId.codeUnits.fold(number * 7, (a, b) => a + b);
    final x = const [-1.0, 1.0, 0.0, 1.0, -1.0][mix % 5];
    final y = mix ~/ 5 % 2 == 0 ? 0.0 : 1.0;
    if (!kick.scored) {
      return PenaltyKickPlan(ballX: x, ballY: y, keeperX: x, keeperY: y);
    }
    // Beaten: he goes the other way, or to a side when it is in the middle.
    final other = x == 0 ? (mix.isEven ? 1.0 : -1.0) : -x;
    return PenaltyKickPlan(ballX: x, ballY: y, keeperX: other, keeperY: 0);
  }

  /// -1 left, 0 middle, 1 right; 0 low, 1 high, as the taker sees it.
  final double ballX, ballY, keeperX, keeperY;
}

/// The clock of the shoot-out, in milliseconds after the last whistle.
abstract final class PenaltyClock {
  /// The goal comes in before the first kick.
  static const leadMs = 1500.0;
  static const kickMs = 2200.0;

  /// In a kick: the taker shoots, and the ball arrives.
  static const shotAt = 900.0, arrivesAt = 1250.0;

  static double lengthMs(int kicks) => leadMs + kicks * kickMs;

  /// The kick on screen at [ms], and how far it is in milliseconds.
  static (int, double) at(double ms, int kicks) {
    final t = ms - leadMs;
    if (t < 0) return (0, 0);
    final kick = (t / kickMs).floor().clamp(0, kicks - 1);
    return (kick, (t - kick * kickMs).clamp(0, kickMs));
  }

  /// How many kicks have a result at [ms].
  static int decided(double ms, int kicks) =>
      ((ms - leadMs - arrivesAt) / kickMs).floor().clamp(-1, kicks - 1) + 1;
}
