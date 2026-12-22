import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/widgets/squad_card.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/features/draft/table_layout.dart';

void main() {
  /// The corners of a fan card after it is turned.
  List<Offset> corners(FanPlace place) => [
    for (final (x, y) in [(-1, -1), (1, -1), (1, 1), (-1, 1)])
      () {
        final dx = x * SquadCard.size.width / 2;
        final dy = y * SquadCard.size.height / 2;
        return place.center +
            Offset(
              dx * cos(place.angle) - dy * sin(place.angle),
              dx * sin(place.angle) + dy * cos(place.angle),
            );
      }(),
  ];

  for (final size in const [Size(393, 744), Size(402, 778), Size(440, 860)]) {
    test('both fans fit on a ${size.width.round()} wide table', () {
      final layout = TableLayout(size, Side.home);
      final open = layout.card
          .inflate(TableLayout.lean)
          .expandToInclude(layout.status);
      for (final side in Side.values) {
        for (var count = 1; count <= 9; count++) {
          for (var i = 0; i < count; i++) {
            final place = layout.fan(side, i, count.toDouble());
            for (final corner in corners(place)) {
              expect(corner.dx, inInclusiveRange(0, size.width));
              expect(open.contains(corner), isFalse, reason: '$side $i');
            }
          }
        }
      }
      expect(layout.card.width, greaterThan(250));
    });
  }

  test('the first card is centred and the fan opens around it', () {
    final layout = TableLayout(const Size(402, 778), Side.home);
    for (final side in Side.values) {
      final middle = layout.crest(side).center.dx;
      expect(layout.fan(side, 0, 1).center.dx, closeTo(middle, 1e-9));
      expect(layout.fan(side, 0, 1).angle, closeTo(0, 1e-9));
      for (var count = 2; count <= 9; count++) {
        final left = layout.fan(side, 0, count.toDouble()).center.dx;
        final right = layout.fan(side, count - 1, count.toDouble()).center.dx;
        expect(middle - left, closeTo(right - middle, 1e-9));
        expect(
          left,
          lessThan(layout.fan(side, 0, count - 1.0).center.dx + 1e-9),
        );
      }
    }
  });
}
