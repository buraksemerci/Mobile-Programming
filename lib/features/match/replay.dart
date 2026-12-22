import '../../core/sim/engine/match_engine.dart';

/// When each recorded step of a period is shown. A half takes about 22
/// seconds; the last ten minutes run slower while one goal still decides.
class Replay {
  Replay(this.recording) {
    var at = 0.0;
    for (final frame in recording.frames) {
      _starts.add(at);
      at += _msPerStep * (_isTense(frame) ? 1 / .65 : 1);
    }
    lengthMs = at;
  }

  /// 22 seconds for the 40 seconds of play in a half.
  static const _msPerStep = step * 1000 * 22 / halfSeconds;

  final Recording recording;
  final _starts = <double>[];
  late final double lengthMs;

  /// Screen time at which step [tick] starts.
  double startOf(int tick) => _starts[tick.clamp(0, _starts.length - 1)];

  /// Screen times at which the ball is played from the centre spot.
  late final List<double> kickOffs = [
    for (var i = 1; i < recording.frames.length; i++)
      if (recording.frames[i - 1].dead == DeadBall.kickOff &&
          recording.frames[i].dead == null)
        _starts[i],
  ];

  bool _isTense(Frame f) =>
      recording.period == 2 &&
      f.minute >= 80 &&
      (f.score[0] - f.score[1]).abs() < 2;

  /// The step on screen at [ms] and how far it is towards the next one.
  (int, double) at(double ms) {
    final frames = recording.frames;
    if (ms <= 0) return (0, 0);
    if (ms >= lengthMs) return (frames.length - 1, 0);
    var lo = 0, hi = _starts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_starts[mid] <= ms) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final next = lo + 1 < _starts.length ? _starts[lo + 1] : lengthMs;
    return (lo, ((ms - _starts[lo]) / (next - _starts[lo])).clamp(0, 1));
  }
}
