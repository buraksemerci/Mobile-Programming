/// How seldom something comes out of a pack.
enum Rarity {
  common,
  rare,
  epic,
  legendary;

  Rarity get next => values[index == values.length - 1 ? index : index + 1];
}
