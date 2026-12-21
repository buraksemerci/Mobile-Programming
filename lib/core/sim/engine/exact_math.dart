/// Elementary functions built from + - * / and sqrt only. Those are exact in
/// IEEE arithmetic on every phone, while the platform's sin or exp may differ
/// in the last bit. Two phones must play the very same match, so the engine
/// uses these.
library;

import 'dart:math' as math;

const pi = 3.141592653589793;
const _ln2 = 0.6931471805599453;

double sqrt(double x) => math.sqrt(x);

double hypot(double x, double y) => sqrt(x * x + y * y);

double exp(double x) {
  if (x < -700) return 0;
  final k = (x / _ln2).round();
  final r = x - k * _ln2;
  // Taylor series; |r| <= ln 2 / 2.
  var term = 1.0;
  var sum = 1.0;
  for (var n = 1; n < 16; n++) {
    term *= r / n;
    sum += term;
  }
  var scale = 1.0;
  for (var i = 0; i < k.abs(); i++) {
    scale *= 2;
  }
  return k >= 0 ? sum * scale : sum / scale;
}

/// Brings [x] into [-pi, pi].
double _reduce(double x) => x - (x / (2 * pi)).round() * 2 * pi;

double sin(double x) {
  final r = _reduce(x);
  var term = r;
  var sum = r;
  for (var n = 1; n < 12; n++) {
    term *= -r * r / ((2 * n) * (2 * n + 1));
    sum += term;
  }
  return sum;
}

double cos(double x) {
  final r = _reduce(x);
  var term = 1.0;
  var sum = 1.0;
  for (var n = 1; n < 12; n++) {
    term *= -r * r / ((2 * n - 1) * (2 * n));
    sum += term;
  }
  return sum;
}

double atan(double z) {
  if (z.abs() > 1) return (z > 0 ? pi / 2 : -pi / 2) - atan(1 / z);
  // Halve the angle twice, so the series converges fast.
  var a = z;
  for (var i = 0; i < 2; i++) {
    a = a / (1 + sqrt(1 + a * a));
  }
  var term = a;
  var sum = a;
  for (var n = 1; n < 14; n++) {
    term *= -a * a;
    sum += term / (2 * n + 1);
  }
  return sum * 4;
}

double atan2(double y, double x) {
  if (x > 0) return atan(y / x);
  if (x < 0) return atan(y / x) + (y >= 0 ? pi : -pi);
  if (y > 0) return pi / 2;
  if (y < 0) return -pi / 2;
  return 0;
}
