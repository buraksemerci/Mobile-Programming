import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/draft/player_pool.dart';
import '../../core/models/club.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/models/team_plan.dart';
import '../../core/sim/penalty_duel.dart';
import '../../core/sim/team_score.dart';
import '../../services/game_store.dart';
import 'penalty_screen.dart';

/// Only the shoot-out, against the bot, with two squads out of the hat and my
/// own keeper with his boosts. Nothing is won or lost.
class PenaltyPractice extends StatefulWidget {
  const PenaltyPractice({
    super.key,
    required this.store,
    required this.players,
    required this.rival,
    this.seed,
  });

  final GameStore store;
  final List<PlayerCard> players;
  final Club rival;

  /// Fixes the first series, for tests.
  final int? seed;

  @override
  State<PenaltyPractice> createState() => _PenaltyPracticeState();
}

class _PenaltyPracticeState extends State<PenaltyPractice> {
  late final _random = Random(widget.seed);
  late final _bot = PenaltyBot(_random);
  late PenaltyDuel _duel = _draw();

  PenaltyDuel _draw() {
    final seed = _random.nextInt(0x7fffffff);
    final pool = generatePool(widget.players, seed);
    final mine = bestPlan([for (var i = 0; i < pool.length; i += 2) pool[i]]);
    return PenaltyDuel({
      Side.home: TeamPlan(
        formation: mine.formation,
        lineup: mine.lineup,
        tactic: mine.tactic,
        boostIds: widget.store.boostIds,
        boostLevels: widget.store.boostLevels,
      ),
      Side.away: bestPlan([for (var i = 1; i < pool.length; i += 2) pool[i]]),
    }, seed);
  }

  @override
  Widget build(BuildContext context) => PenaltyScreen(
    key: ObjectKey(_duel),
    clubs: {Side.home: widget.store.club!, Side.away: widget.rival},
    me: Side.home,
    duel: _duel,
    rivalZone: (mine) async =>
        _bot.answer(mine, isMyShot: _duel.side == Side.home),
    keeper: widget.store.keeper,
    onOver: () => Navigator.pop(context),
    onAgain: () => setState(() => _duel = _draw()),
  );
}
