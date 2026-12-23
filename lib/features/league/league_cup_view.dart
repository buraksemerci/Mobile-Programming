import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/club.dart';
import '../../core/models/league.dart';
import '../../core/models/league_cup.dart';
import 'league_model.dart';

/// The cup of the league: who is in, then the ties of every round up to the
/// final, with my next match under them.
class LeagueCupView extends StatelessWidget {
  const LeagueCupView({
    super.key,
    required this.league,
    required this.model,
    required this.onMatch,
  });

  final League league;
  final LeagueModel model;
  final ValueChanged<LeagueResult> onMatch;

  @override
  Widget build(BuildContext context) {
    final text = context.text, cup = league.cup;
    if (cup == null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 24,
        children: [
          const Center(
            child: Halo(
              color: FbdColors.ink,
              width: 7,
              edge: 3,
              child: FbdIcon('league', size: 130, color: FbdColors.tierGold),
            ),
          ),
          FbdButton(text.cupFound, onPressed: model.foundCup),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Expanded(
          child: cup.isStarted
              ? CupRounds(league: league, cup: cup, onMatch: onMatch)
              : _places(cup),
        ),
        _action(text, cup),
      ],
    );
  }

  Club? _club(String? uid) => uid == null ? null : league.member(uid)?.club;

  /// Eight places that fill up.
  Widget _places(LeagueCup cup) => LayoutBuilder(
    builder: (context, box) {
      final height = ((box.maxHeight - 12) / 2).clamp(60.0, 132.0);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          for (var row = 0; row < 2; row++)
            SizedBox(
              height: height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  for (var i = row * 4; i < row * 4 + 4; i++)
                    Expanded(
                      child: CustomPaint(
                        painter: SlabPainter(
                          i < cup.players.length
                              ? FbdColors.ink
                              : FbdColors.sunken,
                          lip: 5,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(9, 9, 9, 14),
                          child: switch (_club(
                            cup.players.elementAtOrNull(i),
                          )) {
                            final club? => FittedBox(
                              child: SizedBox(
                                width: 60,
                                height: 70,
                                child: ClubCrest(club, hasEdge: true),
                              ),
                            ),
                            null => null,
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  /// What I can do now.
  Widget _action(AppText text, LeagueCup cup) {
    final me = league.me, isOwner = cup.owner == me;
    if (!cup.isStarted && !cup.isDone) {
      final isIn = cup.players.contains(me);
      if (isIn && isOwner) {
        return Row(
          spacing: 10,
          children: [
            Expanded(
              flex: 2,
              child: FbdButton(
                text.cupStart,
                icon: const FbdIcon('league', size: 40, color: FbdColors.paper),
                onPressed: cup.players.length >= LeagueCup.minPlayers
                    ? model.startCup
                    : null,
              ),
            ),
            // Nobody has to wait for ever for others to join.
            Expanded(
              child: FbdButton(
                text.cupEnd,
                style: FbdButtonStyle.secondary,
                onPressed: model.endCup,
              ),
            ),
          ],
        );
      }
      if (isIn) return _words(text.cupWait);
      return FbdButton(
        text.cupJoin,
        onPressed: cup.isFull ? null : model.joinCup,
      );
    }
    if (cup.winner case final winner?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          _words('${text.cupChampion} · ${_club(winner)?.name ?? ''}'),
          FbdButton(text.cupFound, onPressed: model.foundCup),
        ],
      );
    }
    if (cup.isDone) {
      return FbdButton(text.cupFound, onPressed: model.foundCup);
    }
    final tie = cup.nextOf(me);
    final rival = tie?.rivalOf(me);
    final isCalling = rival != null && model.caller.calling == rival;
    return Row(
      spacing: 10,
      children: [
        Expanded(
          flex: 2,
          child: tie == null || rival == null
              ? _words(text.cupWait)
              : FbdButton(
                  isCalling
                      ? text.callBack
                      : '${text.play} · ${_club(rival)?.code ?? ''}',
                  style: isCalling
                      ? FbdButtonStyle.secondary
                      : FbdButtonStyle.primary,
                  icon: const FbdIcon(
                    'whistle',
                    size: 40,
                    color: FbdColors.paper,
                  ),
                  onPressed: model.caller.isJoining
                      ? null
                      : () => model.playTie(tie),
                ),
        ),
        if (isOwner)
          Expanded(
            child: FbdButton(
              text.cupEnd,
              style: FbdButtonStyle.secondary,
              onPressed: model.endCup,
            ),
          ),
      ],
    );
  }

  Widget _words(String words) => CustomPaint(
    painter: const SlabPainter(FbdColors.ink, lip: 0),
    child: Container(
      height: 50,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: PlainNumber(
          nameUpperCase(words),
          size: 18,
          color: FbdColors.tierGold,
        ),
      ),
    ),
  );
}

/// One column for each round; a tie stands between the two it comes from. A
/// played one opens its match.
class CupRounds extends StatelessWidget {
  const CupRounds({
    super.key,
    required this.league,
    required this.cup,
    required this.onMatch,
  });

  final League league;
  final LeagueCup cup;
  final ValueChanged<LeagueResult> onMatch;

  Club? _club(String? uid) => uid == null ? null : league.member(uid)?.club;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final slot = box.maxHeight / cup.rounds.first.length;
      final height = (slot - 10).clamp(44.0, 76.0);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final round in cup.rounds)
            Expanded(
              child: Column(
                children: [
                  for (final tie in round)
                    Expanded(
                      child: Center(
                        child: SizedBox(
                          height: height,
                          child: _tie(tie, isFinal: round.length == 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget _tie(CupTie tie, {required bool isFinal}) {
    final isMine = tie.has(league.me);
    Widget half(String? uid) {
      final club = _club(uid);
      final isOut = tie.winner != null && tie.winner != uid;
      final goals = uid == null ? null : tie.goals(uid);
      return Expanded(
        child: Opacity(
          opacity: isOut ? .5 : 1,
          child: Row(
            spacing: 6,
            children: [
              AspectRatio(
                aspectRatio: ClubCrest.aspectRatio,
                child: club == null ? null : ClubCrest(club, hasEdge: true),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: PlainNumber(club?.code ?? '–', size: 18),
                ),
              ),
              if (goals != null)
                PlainNumber(
                  '$goals',
                  size: 19,
                  color: isOut ? FbdColors.paper : FbdColors.tierGold,
                ),
            ],
          ),
        ),
      );
    }

    final stack = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: SlabPainter(
              isMine ? const Color(0xFF1D4666) : FbdColors.ink,
              lip: 5,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 5, 8, 10),
              child: Column(
                spacing: 3,
                children: [
                  half(tie.home),
                  // Through without a match.
                  if (tie.away != null || tie.winner == null) half(tie.away),
                ],
              ),
            ),
          ),
        ),
        if (isFinal)
          const Positioned(
            left: 0,
            right: 0,
            top: -52,
            child: Center(
              child: Halo(
                color: FbdColors.ink,
                child: FbdIcon('league', size: 46, color: FbdColors.tierGold),
              ),
            ),
          ),
      ],
    );
    final result = tie.result;
    if (result == null) return stack;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.select();
          onMatch(result);
        },
        child: stack,
      ),
    );
  }
}

/// A cup that is over: its champion and every match on the way there.
class CupScreen extends StatelessWidget {
  const CupScreen({
    super.key,
    required this.league,
    required this.cup,
    required this.onMatch,
  });

  final League league;
  final LeagueCup cup;
  final void Function(BuildContext context, LeagueResult result) onMatch;

  @override
  Widget build(BuildContext context) {
    final champion = league.member(cup.winner!)?.club;
    return PaperScaffold(
      body: SafeArea(
        minimum: const EdgeInsets.only(bottom: 24),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StageSlide(
                    from: AxisDirection.up,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Transform.translate(
                        offset: const Offset(-12, 0),
                        child: FbdIconButton(
                          'close',
                          label: context.text.close,
                          onPressed: () => Stage.maybeOf(context)?.close(),
                        ),
                      ),
                    ),
                  ),
                  StageSlide(
                    from: AxisDirection.left,
                    child: _champion(context.text, champion),
                  ),
                  const SizedBox(height: 64),
                  Expanded(
                    child: StageSlide(
                      from: AxisDirection.right,
                      delay: .1,
                      child: CupRounds(
                        league: league,
                        cup: cup,
                        onMatch: (result) => onMatch(context, result),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _champion(AppText text, Club? club) => SizedBox(
    height: 110,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 40,
          right: 0,
          top: 20,
          height: 70,
          child: InkBar(),
        ),
        if (club != null)
          Positioned(
            left: 0,
            top: 0,
            child: Halo(
              color: FbdColors.ink,
              child: SizedBox(
                height: 108,
                width: 108 * ClubCrest.aspectRatio,
                child: ClubCrest(club, hasEdge: true),
              ),
            ),
          ),
        Positioned(
          left: 112,
          right: 14,
          top: 20,
          height: 70,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                PlainNumber(nameUpperCase(club?.name ?? '–'), size: 26),
                PlainNumber(
                  text.cupChampion,
                  size: 18,
                  color: FbdColors.tierGold,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
