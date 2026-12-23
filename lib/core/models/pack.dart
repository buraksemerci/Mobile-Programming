import 'dart:math';

import 'keeper_boost.dart';
import 'rarity.dart';

export 'rarity.dart';

/// A gift for a win. What is in it is settled when it drops; the taps that
/// open it only show how far it rises.
class Pack {
  const Pack({
    required this.rises,
    required this.boostId,
    required this.count,
    this.isFirst = false,
    this.opensAt,
  });

  /// The one every new player gets after his first match: it rises with every
  /// tap, and its cards are enough to unlock a boost and raise it once.
  static const first = Pack(
    rises: [true, true, true],
    boostId: 'cat_reflexes',
    count: 4,
    isFirst: true,
  );

  /// What a win gives. Boosts that cannot rise any more stay out of it.
  factory Pack.draw(
    Random random, {
    required bool Function(KeeperBoost) isFull,
  }) {
    final chance = random.nextDouble();
    final taps = chance < .6
        ? 1
        : chance < .9
        ? 2
        : 3;
    final rises = [for (var i = 0; i < taps; i++) random.nextBool()];
    final up = rises.where((isUp) => isUp).length;
    final (rarity, count) = switch (Rarity.values[up]) {
      Rarity.common => (Rarity.common, 2),
      Rarity.rare => (Rarity.common, 4),
      Rarity.epic => (Rarity.rare, 3),
      Rarity.legendary => (Rarity.legendary, 3),
    };
    final useful = [
      for (final boost in keeperBoosts)
        if (!isFull(boost)) boost,
    ];
    final wanted = [
      for (final boost in useful)
        if (boost.rarity == rarity) boost,
    ];
    final from = wanted.isNotEmpty
        ? wanted
        : useful.isNotEmpty
        ? useful
        : keeperBoosts;
    return Pack(
      rises: rises,
      boostId: from[random.nextInt(from.length)].id,
      count: count,
    );
  }

  /// How many lie in the menu at once.
  static const slots = 4;

  /// For every tap, whether the pack gets rarer.
  final List<bool> rises;

  /// Whose cards are in it, and how many.
  final String boostId;
  final int count;
  final bool isFirst;

  /// When it can be opened; null until its wait is started.
  final DateTime? opensAt;

  /// More taps, longer wait. The first pack opens at once.
  Duration get wait => isFirst
      ? Duration.zero
      : Duration(hours: const [1, 3, 8][rises.length - 1]);

  bool isReady(DateTime now) =>
      isFirst || (opensAt != null && !now.isBefore(opensAt!));

  bool isWaiting(DateTime now) => opensAt != null && !isReady(now);

  Pack startedAt(DateTime now) => Pack(
    rises: rises,
    boostId: boostId,
    count: count,
    isFirst: isFirst,
    opensAt: now.add(wait),
  );

  Rarity get rarity => after(rises.length);

  /// What it is after [taps] taps.
  Rarity after(int taps) => rises
      .take(taps)
      .where((isUp) => isUp)
      .fold(Rarity.common, (r, _) => r.next);

  factory Pack.fromJson(Map<String, dynamic> json) => Pack(
    rises: (json['rises'] as List).cast<bool>(),
    boostId: json['boost'] as String,
    count: json['count'] as int,
    isFirst: json['first'] as bool? ?? false,
    opensAt: switch (json['opensAt']) {
      final String at => DateTime.parse(at),
      _ => null,
    },
  );

  Map<String, dynamic> toJson() => {
    'rises': rises,
    'boost': boostId,
    'count': count,
    'first': isFirst,
    if (opensAt case final at?) 'opensAt': at.toIso8601String(),
  };
}
