import '../models/formation.dart';
import '../models/player_card.dart';

/// Why two neighbours play better together.
enum BondType {
  /// Two good passers find each other.
  pass,

  /// A good passer sends a fast player away.
  run,

  /// Two strong defenders close the door.
  wall,

  /// A leader lifts whoever plays next to him.
  leader,
}

/// Chemistry between the players in slots [a] and [b].
typedef Bond = ({int a, int b, BondType type});

/// From here on a player counts as a good passer or a strong defender.
const _goodPassing = 80;
const _strongDefence = 80;

BondType? bondBetween(PlayerCard a, PlayerCard b) {
  final passers = [a, b].where((card) => card.pas >= _goodPassing).length;
  if (a.def >= _strongDefence && b.def >= _strongDefence) return BondType.wall;
  if (passers == 2) return BondType.pass;
  if (a.pas >= _goodPassing && b.style == PlayStyle.fast ||
      b.pas >= _goodPassing && a.style == PlayStyle.fast) {
    return BondType.run;
  }
  if (a.style == PlayStyle.leader || b.style == PlayStyle.leader) {
    return BondType.leader;
  }
  return null;
}

/// All bonds of a line-up; `lineup[i]` plays in `formation.slots[i]`.
List<Bond> bondsOf(Formation formation, List<PlayerCard> lineup) => [
  for (final (a, b) in formation.links)
    if (bondBetween(lineup[a], lineup[b]) case final type?)
      (a: a, b: b, type: type),
];
