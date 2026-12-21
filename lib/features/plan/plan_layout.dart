import 'dart:ui';

import '../../app/widgets/squad_card.dart';
import '../../core/models/formation.dart';

/// Where everything lies on the plan screen. Uses the size of the draft table.
/// The substitutes sit in a drawer at the right edge, beside the keeper; while
/// it is shut the keeper stands in the middle of his goal.
class PlanLayout {
  const PlanLayout(this.size, {required this.substitutes, this.drawer = 1});

  static const margin = 20.0;

  /// Height of the place name above a card.
  static const labelHeight = 20.0;

  static const _benchGap = 8.0;

  final Size size;
  final int substitutes;

  /// How far the bench drawer is open, 0 to 1.
  final double drawer;

  /// Width of the handle that stays at the edge while the drawer is shut.
  static const handleWidth = 26.0;

  double get _width => size.width - 2 * margin;

  Rect get header => const Offset(margin, 0) & Size(_width, 58);

  /// The team panel; its medallion and objects stick out of the bar.
  Rect get team => const Offset(margin, 56) & Size(_width, 84);

  /// What of the panel no card may cover: its bar and its medallion.
  List<Rect> get teamParts => [
    Rect.fromLTWH(team.left, team.top + 20, team.width, 44),
    Rect.fromLTWH(team.left, team.top + 10, 64, 64),
  ];
  Rect get ready => Offset(margin, size.height - 50) & Size(_width, 50);
  Rect get _pickers => Offset(margin, ready.top - 64) & Size(_width, 48);
  Rect get formations =>
      _pickers.topLeft & Size((_width - 10) / 2, _pickers.height);
  Rect get tactics => formations.shift(Offset((_width + 10) / 2, 0));
  Rect get _pitch => Rect.fromLTRB(
    margin,
    team.top + 66,
    size.width - margin,
    tactics.top - 4,
  );

  /// The card in outfield [slot] with its place name above it.
  /// The substitutes follow after the last slot.
  Rect slot(Formation formation, int slot) {
    if (slot >= Formation.teamSize) {
      return _substitute(slot - Formation.teamSize);
    }
    final rows = [
      for (final part in formation.label.split('-')) int.parse(part),
    ];
    var row = 0;
    var column = slot;
    while (column >= rows[row]) {
      column -= rows[row];
      row++;
    }
    return _place(row + 1, (column + 1) / (rows[row] + 1));
  }

  /// Where the substitutes sit, next to my goal, as far as the drawer is
  /// open.
  Rect get bench {
    final width = substitutes * (SquadCard.size.width + _benchGap) + _benchGap;
    final open = size.width - margin - width;
    return Rect.fromLTWH(
      open + (size.width - open) * (1 - drawer),
      _place(0, 0.5).top,
      width,
      _place(0, 0.5).height,
    );
  }

  /// The tab on the open side of the drawer that opens and shuts it.
  Rect get handle => Rect.fromLTWH(
    bench.left - handleWidth,
    bench.center.dy - 28,
    handleWidth,
    56,
  );

  Rect _substitute(int index) =>
      Offset(
        bench.left + _benchGap + index * (SquadCard.size.width + _benchGap),
        bench.top,
      ) &
      Size(SquadCard.size.width, bench.height);

  /// In the middle of his goal, or of what the open bench leaves free.
  Rect get keeper => keeperWith(drawer);

  Rect keeperWith(double open) {
    final place = _place(0, 0.5);
    final width = substitutes * (SquadCard.size.width + _benchGap) + _benchGap;
    final free = (margin + size.width - margin - width) / 2;
    return place.shift(Offset((free - place.center.dx) * open, 0));
  }

  /// [row] 0 is my goal line, 3 the attack; [across] runs from 0 to 1.
  Rect _place(int row, double across) {
    final rowHeight = _pitch.height / 4;
    // Two players stand at a quarter from each side, three near the edges.
    final x = 0.5 + (across - 0.5) * 1.36;
    return Rect.fromCenter(
      center: Offset(
        _pitch.left + _pitch.width * x,
        _pitch.bottom - (row + 0.5) * rowHeight,
      ),
      width: SquadCard.size.width,
      height: SquadCard.size.height + labelHeight,
    );
  }
}
