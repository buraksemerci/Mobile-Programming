import 'rarity.dart';
import 'tactic.dart';

/// A keeper upgrade. Three are equipped per match. Effects are small on
/// purpose: no combination may make a keeper unbeatable.
class KeeperBoost {
  const KeeperBoost(
    this.id,
    this.name,
    this.description, {
    this.score = 0,
    this.penaltySave = 0,
    this.against,
    this.rarity = Rarity.common,
    this.unlockMatches = 0,
    this.unlockWins = 0,
  });

  final String id;
  final String name;
  final String description;

  /// Added to the team score, only against [against] when that is set.
  final double score;

  /// Lowers the scoring chance of every penalty faced.
  final double penaltySave;
  final Tactic? against;
  final Rarity rarity;

  final int unlockMatches;
  final int unlockWins;

  /// Display points; the engine adds [score] at four times this weight.
  int get keeperPoints => (score * 4).round();

  /// Cards that raise a boost from level 1 to 2 and from 2 to 3.
  static const levelCards = [3, 8];
  static const maxLevel = 3;

  /// Every level adds a quarter.
  static double _growth(int level) => 1 + .25 * (level - 1);

  int keeperPointsAt(int level) => (score * 4 * _growth(level)).round();
  double penaltySaveAt(int level) => penaltySave * _growth(level);

  /// The same boost as strong as it is at [level].
  KeeperBoost at(int level) => level <= 1
      ? this
      : KeeperBoost(
          id,
          name,
          description,
          score: score * _growth(level.clamp(1, maxLevel)),
          penaltySave: penaltySaveAt(level.clamp(1, maxLevel)),
          against: against,
          rarity: rarity,
          unlockMatches: unlockMatches,
          unlockWins: unlockWins,
        );

  bool isUnlocked({required int matches, required int wins}) =>
      matches >= unlockMatches && wins >= unlockWins;

  static const equippedCount = 3;

  static KeeperBoost byId(String id) =>
      keeperBoosts.firstWhere((boost) => boost.id == id);
}

const keeperBoosts = <KeeperBoost>[
  KeeperBoost('safe_hands', 'Safe hands', 'Steady in open play', score: 0.2),
  KeeperBoost(
    'sweeper',
    'Sweeper',
    'Beats counter attacks',
    score: 0.5,
    against: Tactic.counter,
  ),
  KeeperBoost(
    'spot_reader',
    'Spot reader',
    'Better on penalties',
    penaltySave: 0.03,
  ),
  KeeperBoost(
    'calm_feet',
    'Calm feet',
    'Plays through the press',
    score: 0.5,
    against: Tactic.press,
  ),
  KeeperBoost(
    'cat_reflexes',
    'Cat reflexes',
    'Quick from close range',
    score: 0.3,
    unlockMatches: 3,
  ),
  KeeperBoost(
    'long_arms',
    'Long arms',
    'Reaches the corners',
    score: 0.2,
    penaltySave: 0.01,
    unlockMatches: 5,
  ),
  KeeperBoost(
    'patient',
    'Patient',
    'Waits out long possession',
    score: 0.5,
    against: Tactic.possession,
    unlockMatches: 7,
  ),
  KeeperBoost(
    'long_throw',
    'Long throw',
    'Starts attacks early',
    score: 0.3,
    unlockMatches: 10,
  ),
  KeeperBoost(
    'line_dancer',
    'Line dancer',
    'Distracts the taker',
    rarity: Rarity.rare,
    penaltySave: 0.04,
    unlockMatches: 12,
  ),
  KeeperBoost(
    'loud_voice',
    'Loud voice',
    'Organises the defence',
    score: 0.3,
    unlockMatches: 15,
  ),
  KeeperBoost(
    'first_win',
    'Winning habit',
    'Confidence from a win',
    score: 0.3,
    unlockWins: 1,
  ),
  KeeperBoost(
    'high_claim',
    'High claim',
    'Owns the six-yard box',
    rarity: Rarity.rare,
    score: 0.3,
    unlockWins: 3,
  ),
  KeeperBoost(
    'second_wind',
    'Second wind',
    'Sharp until the end',
    rarity: Rarity.rare,
    score: 0.2,
    penaltySave: 0.02,
    unlockWins: 5,
  ),
  KeeperBoost(
    'press_breaker',
    'Press breaker',
    'Passes over the press',
    rarity: Rarity.rare,
    score: 0.7,
    against: Tactic.press,
    unlockWins: 7,
  ),
  KeeperBoost(
    'last_man',
    'Last man',
    'Wins one-on-ones on the break',
    rarity: Rarity.rare,
    score: 0.7,
    against: Tactic.counter,
    unlockWins: 9,
  ),
  KeeperBoost(
    'wall',
    'The wall',
    'Hard to pass around',
    rarity: Rarity.rare,
    score: 0.7,
    against: Tactic.possession,
    unlockWins: 11,
  ),
  KeeperBoost(
    'ice_cold',
    'Ice cold',
    'Never moves first',
    rarity: Rarity.legendary,
    penaltySave: 0.05,
    unlockWins: 13,
  ),
  KeeperBoost(
    'fingertips',
    'Fingertips',
    'Saves what looked in',
    rarity: Rarity.rare,
    score: 0.4,
    unlockWins: 16,
  ),
  KeeperBoost(
    'commander',
    'Commander',
    'Leads from the back',
    rarity: Rarity.legendary,
    score: 0.4,
    penaltySave: 0.01,
    unlockWins: 20,
  ),
  KeeperBoost(
    'club_legend',
    'Club legend',
    'A bit of everything',
    rarity: Rarity.legendary,
    score: 0.4,
    penaltySave: 0.03,
    unlockWins: 25,
  ),
];
