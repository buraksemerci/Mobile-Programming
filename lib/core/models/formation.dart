import 'player_card.dart';

/// One outfield place in a formation.
class FormationSlot {
  const FormationSlot(this.label, this.natural, this.wantedStyle);

  final String label;

  /// Positions that play here without a penalty.
  final Set<Position> natural;

  /// Style that earns a chemistry point in this slot.
  final PlayStyle wantedStyle;
}

const _cb = FormationSlot('CB', {Position.cb}, PlayStyle.physical);
const _lb = FormationSlot('LB', {Position.fb}, PlayStyle.fast);
const _rb = FormationSlot('RB', {Position.fb}, PlayStyle.fast);
const _cm = FormationSlot('CM', {
  Position.dm,
  Position.am,
}, PlayStyle.technical);
const _dm = FormationSlot('DM', {Position.dm}, PlayStyle.physical);
const _am = FormationSlot('AM', {Position.am}, PlayStyle.technical);
const _lm = FormationSlot('LM', {Position.wg}, PlayStyle.fast);
const _rm = FormationSlot('RM', {Position.wg}, PlayStyle.fast);
const _st = FormationSlot('ST', {Position.st}, PlayStyle.physical);

/// Outfield formations (the keeper is fixed). Slots run from back to front,
/// left to right; [links] are index pairs of neighbours for chemistry.
enum Formation {
  f231(
    '2-3-1',
    [_cb, _cb, _lm, _cm, _rm, _st],
    [(0, 1), (0, 2), (1, 4), (0, 3), (1, 3), (2, 3), (3, 4), (3, 5)],
  ),
  f321(
    '3-2-1',
    [_lb, _cb, _rb, _dm, _am, _st],
    [(0, 1), (1, 2), (0, 3), (1, 3), (2, 4), (3, 4), (4, 5), (3, 5)],
  ),
  f222(
    '2-2-2',
    [_cb, _cb, _dm, _am, _st, _st],
    [(0, 1), (0, 2), (1, 3), (2, 3), (2, 4), (3, 5), (4, 5)],
  ),
  f312(
    '3-1-2',
    [_lb, _cb, _rb, _cm, _st, _st],
    [(0, 1), (1, 2), (0, 3), (1, 3), (2, 3), (3, 4), (3, 5), (4, 5)],
  );

  const Formation(this.label, this.slots, this.links);
  final String label;
  final List<FormationSlot> slots;
  final List<(int, int)> links;
}
