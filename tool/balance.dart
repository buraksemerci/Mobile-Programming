// Plays thousands of drafts between different ways of bidding, with the real
// auction and match rules, to see whether one of them is unfairly strong.
//   dart run tool/balance.dart [drafts] [style,style ...]
import 'dart:io';
import 'dart:math';

import 'package:football_blind_draft/core/bot/bot_player.dart';
import 'package:football_blind_draft/core/draft/auction_engine.dart';
import 'package:football_blind_draft/core/draft/auction_state.dart';
import 'package:football_blind_draft/core/draft/player_pool.dart';
import 'package:football_blind_draft/core/models/player_card.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';
import 'package:football_blind_draft/core/sim/match_run.dart';
import 'package:football_blind_draft/core/sim/team_score.dart';

/// The next bid, or null to let the card go.
typedef Bidder = int? Function(AuctionState state);

typedef Style = Bidder Function(Side side, Random random);

const _engine = AuctionEngine();

/// Never bids.
int? _wait(AuctionState state) => null;

/// Raises by one up to [limit] coins for the open card.
Bidder _upTo(Side side, int Function(AuctionState state) limit) => (state) {
  if (state.leader == side) return null;
  final isFree = state.leader == null && state.opener == side;
  final most = min(limit(state), state.coins[side]!);
  // Nobody has bid on my own card: it may come for nothing.
  if (isFree && state.phase == AuctionPhase.opening) return null;
  return state.bid + 1 <= most ? state.bid + 1 : null;
};

/// One coin for every silver or gold card, never more.
Bidder _bargain(Side side, Random random) =>
    _upTo(side, (state) => state.card.tier == CardTier.bronze ? 0 : 1);

/// Spends on cards that are better than what usually comes, and spreads the
/// coins over the good cards that may still come.
Bidder _sharp(Side side, Random random) => _upTo(side, (state) {
  const usual = 78.0;
  final places = state.squadSize - state.squad(side).length;
  final gain = state.card.overall - usual;
  if (gain <= 0) return 0;
  final left = state.pool.length - state.cardIndex;
  // About half of the cards are worth paying for.
  final wanted = max(1, min(places, (left / 2).ceil()));
  return max(1, (state.coins[side]! / wanted * gain / 6).round());
});

final styles = <String, Style>{
  'bekle': (side, random) => _wait,
  'bot': (side, random) => BotPlayer(side, random: random).decideBid,
  'ucuzcu': _bargain,
  'hesapci': _sharp,
};

/// Asks both in turn until nobody raises any more.
AuctionState playDraft(
  List<PlayerCard> pool,
  Side opener,
  Map<Side, Bidder> bidders,
) {
  var now = 0;
  var state = _engine.start(pool, opener, now);
  while (state.phase != AuctionPhase.finished) {
    final card = state.cardIndex;
    var side = state.opener;
    var refusals = 0;
    while (refusals < 2 &&
        state.cardIndex == card &&
        (state.phase == AuctionPhase.opening ||
            state.phase == AuctionPhase.bidding)) {
      now += 100;
      final amount = bidders[side]!(state);
      if (amount != null && _engine.check(state, side, amount, now) == null) {
        state = _engine.bid(state, side, amount, now);
        side = side.other;
        // The leader cannot raise himself, so one refusal ends it.
        refusals = 1;
      } else {
        refusals++;
        side = side.other;
        if (state.phase == AuctionPhase.opening) {
          now = state.deadline;
          state = _engine.tick(state, now);
          refusals = 0;
        }
      }
    }
    now = state.deadline;
    state = _engine.tick(state, now); // sold
    now = state.deadline;
    state = _engine.tick(state, now); // next card
  }
  return state;
}

/// Both choose their best team before the match and, if they are [awake],
/// again at half time.
MatchResult _play(
  AuctionState state,
  int seed, {
  Set<Side> awake = const {Side.home, Side.away},
}) {
  final before = {
    for (final side in Side.values) side: bestPlan(state.squad(side)),
  };
  final run = MatchRun(before, seed);
  final first = run.firstHalf();
  return run.secondHalf({
    for (final side in Side.values)
      side: awake.contains(side)
          ? bestPlan(
              state.squad(side),
              tired: {
                for (final card in state.squad(side))
                  card: tiredPoints(first.strength[card.id] ?? 1),
              },
            )
          : before[side]!,
  });
}

/// What changing the team at half time is worth between two equal bidders.
void _halfTime() {
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );
  const drafts = 3000;
  var points = 0.0;
  var changes = 0;
  for (var i = 0; i < drafts; i++) {
    final random = Random(i * 7919 + 1);
    final state = playDraft(generatePool(players, i), Side.values[i % 2], {
      for (final side in Side.values) side: styles['bot']!(side, random),
    });
    final me = Side.values[i ~/ 2 % 2];
    final result = _play(state, i, awake: {me});
    changes += result.events
        .where((e) => e.type == MatchEventType.substitution)
        .length;
    points += result.winner == me
        ? 1
        : result.winner == null
        ? 0.5
        : 0;
  }
  stdout.writeln(
    'degistiren %${(100 * points / drafts).toStringAsFixed(1)}, '
    '${(changes / drafts).toStringAsFixed(2)} degisiklik',
  );
}

void main(List<String> args) {
  if (args.firstOrNull == 'devre') return _halfTime();
  final drafts = args.isEmpty ? 2000 : int.parse(args.first);
  final players = parsePlayers(
    File('assets/data/players.json').readAsStringSync(),
  );
  final names = styles.keys.toList();
  final pairs = args.length > 1
      ? [for (final pair in args.skip(1)) pair.split(',')]
      : [
          for (final (i, a) in names.indexed)
            for (final b in names.skip(i)) [a, b],
        ];
  // points of the first (a draw is half a win), its lead in average overall, coins spent by both, and
  // its cards that cost nothing
  for (final [a, b] in pairs) {
    {
      var wins = 0, draws = 0, spentA = 0, spentB = 0, free = 0;
      var gap = 0.0;
      for (var i = 0; i < drafts; i++) {
        final random = Random(i * 7919 + 1);
        // Both sides and both openers equally often.
        final me = i.isEven ? Side.home : Side.away;
        final state = playDraft(
          generatePool(players, i),
          i % 4 < 2 ? Side.home : Side.away,
          {me: styles[a]!(me, random), me.other: styles[b]!(me.other, random)},
        );
        double average(Side side) =>
            state.squad(side).fold(0, (sum, c) => sum + c.overall) /
            state.squadSize;
        gap += average(me) - average(me.other);
        spentA += AuctionEngine.startCoins - state.coins[me]!;
        spentB += AuctionEngine.startCoins - state.coins[me.other]!;
        free += state.picks
            .where((p) => p.side == me && p.price == 0 && !p.auto)
            .length;
        final result = _play(state, i);
        if (result.winner == me) wins++;
        if (result.winner == null) draws++;
      }
      stdout.writeln(
        '$a vs $b'.padRight(22) +
            '%${(100 * (wins + draws / 2) / drafts).toStringAsFixed(1)}'
                .padRight(11) +
            (gap / drafts).toStringAsFixed(2).padRight(13) +
            '${(spentA / drafts).toStringAsFixed(1)} / '
                    '${(spentB / drafts).toStringAsFixed(1)}'
                .padRight(23) +
            (free / drafts).toStringAsFixed(1),
      );
    }
  }
}
