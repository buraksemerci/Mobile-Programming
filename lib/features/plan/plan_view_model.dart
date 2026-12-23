import 'package:flutter/foundation.dart';

import '../../core/models/formation.dart';
import '../../core/models/player_card.dart';
import '../../core/models/tactic.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/chemistry.dart';
import '../../core/sim/team_score.dart';

/// The formation, line-up and tactic while the player is still choosing.
class PlanViewModel extends ChangeNotifier {
  PlanViewModel(
    List<PlayerCard> squad, {
    this.boostIds = const [],
    this.boostLevels = const {},
  }) : _squad = [...squad];

  /// A first order for a squad: the best six from the back of the pitch to the
  /// front, then the substitutes.
  static List<PlayerCard> inOrder(List<PlayerCard> squad) {
    final best = [...squad]..sort((a, b) => b.overall.compareTo(a.overall));
    return [
      ...best.take(Formation.teamSize).toList()
        ..sort((a, b) => a.position.index.compareTo(b.position.index)),
      ...best.skip(Formation.teamSize),
    ];
  }

  final List<String> boostIds;
  final Map<String, int> boostLevels;

  /// One player for each slot of the formation, then the substitutes.
  final List<PlayerCard> _squad;
  Map<PlayerCard, int> _tired = const {};
  bool _isAllOut = false;

  /// How the team stood in the formations seen before.
  final _places = <Formation, List<PlayerCard>>{};
  Formation _formation = Formation.f231;
  late Tactic _tactic = bestTactic(lineup);
  int? _selected;

  Formation get formation => _formation;
  Tactic get tactic => _tactic;
  bool get isAllOut => _isAllOut;
  List<PlayerCard> get squad => List.unmodifiable(_squad);
  List<PlayerCard> get lineup => _squad.sublist(0, Formation.teamSize);

  bool isSubstitute(int slot) => slot >= Formation.teamSize;

  /// The slot that was tapped first, waiting for the one to swap with.
  int? get selected => _selected;

  TeamPlan get plan => TeamPlan(
    formation: _formation,
    lineup: lineup,
    tactic: _tactic,
    boostIds: boostIds,
    boostLevels: boostLevels,
    isAllOut: _isAllOut,
  );

  TeamScore get score => teamScore(plan, tired: _tired);

  List<Bond> get bonds => bondsOf(_formation, lineup);

  /// Points the player in [slot] loses there, or those that the player in
  /// [of] would lose.
  int penalty(int slot, {int? of}) => isSubstitute(slot)
      ? 0
      : positionPenalty(_squad[of ?? slot].position, _formation.slots[slot]);

  /// Points the player in [slot] has lost because he is tired.
  int tired(int slot) => _tired[_squad[slot]] ?? 0;

  bool get isEveryoneInPlace =>
      [for (var slot = 0; slot < Formation.teamSize; slot++) penalty(slot)]
          .every((points) => points == 0);

  /// The team finds its best places in the new formation by itself, or takes
  /// up those it had there before.
  set formation(Formation value) {
    _places[_formation] = lineup;
    _formation = value;
    _selected = null;
    final before = _places[value];
    if (before != null && before.toSet().containsAll(lineup)) {
      _squad.setRange(0, Formation.teamSize, before);
    } else {
      _takePlaces();
    }
    notifyListeners();
  }

  /// Puts the team where it loses the fewest points.
  void takePlaces() {
    _takePlaces();
    notifyListeners();
  }

  void _takePlaces() {
    final team = lineup;
    var best = team;
    var fewest = 1 << 30;
    void place(List<PlayerCard> placed, int lost) {
      if (lost >= fewest) return;
      if (placed.length == team.length) {
        best = placed;
        fewest = lost;
        return;
      }
      final slot = _formation.slots[placed.length];
      for (final card in team) {
        if (placed.contains(card)) continue;
        place([...placed, card], lost + positionPenalty(card.position, slot));
      }
    }

    place(const [], 0);
    _squad.setRange(0, Formation.teamSize, best);
  }

  set tactic(Tactic value) {
    _tactic = value;
    notifyListeners();
  }

  set isAllOut(bool value) {
    _isAllOut = value;
    notifyListeners();
  }

  /// The players have played a half, [strength] tells what each card has
  /// left; the plan is open again.
  void startHalfTime(Map<String, double> strength) {
    _tired = {
      for (final card in _squad) card: tiredPoints(strength[card.id] ?? 1),
    };
    _selected = null;
    notifyListeners();
  }

  /// Picks a player up to carry him to another place.
  void pickUp(int slot) {
    _selected = slot;
    notifyListeners();
  }

  void putDown() {
    _selected = null;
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
    final card = _squad[a];
    _squad[a] = _squad[b];
    _squad[b] = card;
    _selected = null;
    notifyListeners();
  }
}
