import 'player_card.dart';

/// Press beats possession, possession beats counter, counter beats press.
enum Tactic {
  press('Press', PlayStyle.physical),
  possession('Possession', PlayStyle.technical),
  counter('Counter', PlayStyle.fast);

  const Tactic(this.label, this.style);
  final String label;

  /// The players this way of playing is made for.
  final PlayStyle style;

  Tactic get beats => switch (this) {
    press => possession,
    possession => counter,
    counter => press,
  };
}
