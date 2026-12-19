import 'package:flutter/foundation.dart';

import '../../core/models/formation.dart';
import '../../core/models/player_card.dart';
import '../../core/models/tactic.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/team_score.dart';

/// The formation, line-up and tactic while the player is still choosing.
class PlanViewModel extends ChangeNotifier {
  PlanViewModel(List<PlayerCard> lineup, {this.boostIds = const []})
    : _lineup = [...lineup];

  /// A squad from the back of the pitch to the front, as a first line-up.
  static List<PlayerCard> fromBack(List<PlayerCard> squad) =>
      [...squad]..sort((a, b) => a.position.index.compareTo(b.position.index));

  final List<String> boostIds;
  final List<PlayerCard> _lineup;
  Formation _formation = Formation.f231;
  Tactic _tactic = Tactic.press;
  int? _selected;

  Formation get formation => _formation;
  Tactic get tactic => _tactic;
  List<PlayerCard> get lineup => List.unmodifiable(_lineup);

  /// The slot that was tapped first, waiting for the one to swap with.
  int? get selected => _selected;

  TeamPlan get plan => TeamPlan(
    formation: _formation,
    lineup: _lineup,
    tactic: _tactic,
    boostIds: boostIds,
  );

  double get score => teamScore(plan).total;

  /// Points the player in [slot] loses there.
  int penalty(int slot) =>
      positionPenalty(_lineup[slot].position, _formation.slots[slot]);

  bool get isEveryoneInPlace =>
      [for (var slot = 0; slot < _lineup.length; slot++) penalty(slot)]
          .every((points) => points == 0);

  set formation(Formation value) {
    _formation = value;
    _selected = null;
    notifyListeners();
  }

  set tactic(Tactic value) {
    _tactic = value;
    notifyListeners();
  }

  /// The first tap picks a player up, the second one swaps.
  void tap(int slot) {
    final first = _selected;
    if (first == null) {
      _selected = slot;
      notifyListeners();
    } else {
      swap(first, slot);
    }
  }

  void swap(int a, int b) {
    final card = _lineup[a];
    _lineup[a] = _lineup[b];
    _lineup[b] = card;
    _selected = null;
    notifyListeners();
  }
}
