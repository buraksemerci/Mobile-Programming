/// Press beats possession, possession beats counter, counter beats press.
enum Tactic {
  press('Press'),
  possession('Possession'),
  counter('Counter');

  const Tactic(this.label);
  final String label;

  Tactic get beats => switch (this) {
    press => possession,
    possession => counter,
    counter => press,
  };
}
