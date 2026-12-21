import 'player_card.dart';

/// Outfield formations (the keeper is fixed). Slots run from back to front,
/// left to right, and name the position that belongs there; [links] are index
/// pairs of neighbours, between whom chemistry can grow.
enum Formation {
  f231(
    '2-3-1',
    [
      Position.cb,
      Position.cb,
      Position.lw,
      Position.cm,
      Position.rw,
      Position.st,
    ],
    [(0, 1), (0, 2), (1, 4), (0, 3), (1, 3), (2, 3), (3, 4), (3, 5)],
  ),
  f321(
    '3-2-1',
    [
      Position.lb,
      Position.cb,
      Position.rb,
      Position.cdm,
      Position.cam,
      Position.st,
    ],
    [(0, 1), (1, 2), (0, 3), (1, 3), (2, 4), (3, 4), (4, 5), (3, 5)],
  ),
  f222(
    '2-2-2',
    [
      Position.cb,
      Position.cb,
      Position.cdm,
      Position.cam,
      Position.st,
      Position.st,
    ],
    [(0, 1), (0, 2), (1, 3), (2, 3), (2, 4), (3, 5), (4, 5)],
  ),
  f312(
    '3-1-2',
    [
      Position.lb,
      Position.cb,
      Position.rb,
      Position.cm,
      Position.st,
      Position.st,
    ],
    [(0, 1), (1, 2), (0, 3), (1, 3), (2, 3), (3, 4), (3, 5), (4, 5)],
  );

  const Formation(this.label, this.slots, this.links);

  /// Outfield players on the pitch.
  static const teamSize = 6;

  final String label;
  final List<Position> slots;
  final List<(int, int)> links;
}
