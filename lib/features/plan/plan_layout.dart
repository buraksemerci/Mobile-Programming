import 'dart:ui';

import '../../app/widgets/squad_card.dart';
import '../../core/models/formation.dart';

/// Where everything lies on the plan screen. Uses the size of the draft table.
class PlanLayout {
  const PlanLayout(this.size);

  static const margin = 20.0;

  /// Height of the place name above a card.
  static const labelHeight = 20.0;

  final Size size;

  double get _width => size.width - 2 * margin;

  Rect get header => const Offset(margin, 0) & Size(_width, 48);
  Rect get formations => const Offset(margin, 58) & Size(_width, 44);
  Rect get ready => Offset(margin, size.height - 56) & Size(_width, 56);
  Rect get tactics => Offset(margin, ready.top - 58) & Size(_width, 48);
  Rect get _pitch => Rect.fromLTRB(
    margin,
    formations.bottom + 4,
    size.width - margin,
    tactics.top - 4,
  );

  /// The card in outfield [slot] with its place name above it.
  Rect slot(Formation formation, int slot) {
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

  Rect get keeper => _place(0, 0.5);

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
