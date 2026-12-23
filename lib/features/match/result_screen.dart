import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/sounds.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/score_board.dart';
import '../pack/pack_view.dart';
import '../plan/panel_icons.dart';
import '../story/story_words.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/squad_card.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/club.dart';
import '../../core/models/keeper.dart';
import '../../core/models/pack.dart';
import '../../core/models/player_card.dart';
import '../../core/models/side.dart';
import '../../core/sim/match_result.dart';
import 'match_screen.dart';
import 'pitch_painter.dart';

/// S9 · the result, the man of the match and the numbers, one after the
/// other. A tap shows everything at once.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.clubs,
    required this.me,
    required this.result,
    required this.players,
    required this.onAgain,
    required this.onHome,
    this.keeper,
    this.gift,
    this.giftKey,
    this.isMine = true,
    this.isNew = false,
  });

  final Map<Side, Club> clubs;
  final Side me;
  final MatchResult result;
  final Map<String, PlayerCard> players;

  /// Null for a past match, which can only be closed.
  final VoidCallback? onAgain;
  final VoidCallback onHome;

  /// Whether I played it; otherwise the winner is called by his name.
  final bool isMine;

  /// Just played, not looked up.
  final bool isNew;

  /// My own keeper.
  final KeeperLook? keeper;

  /// The pack this match has won. It stays while the rest leaves, so that the
  /// menu can take it over at [giftKey].
  final Pack? gift;
  final GlobalKey? giftKey;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen>
    with TickerProviderStateMixin {
  late final _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..forward();
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final _leave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isNew && widget.result.winner != null) {
      Sounds.play(
        widget.result.winner == widget.me ? Sound.win : Sound.lose,
        volume: .8,
      );
    }
    if (widget.gift == null) return;
    // The gift comes last, when the numbers have been told.
    _show.addStatusListener((status) {
      if (status != AnimationStatus.completed || !_pop.isDismissed) return;
      Haptics.heavy();
      _pop.forward();
    });
  }

  Future<void> _home() async {
    if (widget.gift == null) return widget.onHome();
    if (_leave.isAnimating || _leave.isCompleted) return;
    _show.value = 1;
    _pop.value = 1;
    await _leave.forward().orCancel.catchError((_) {});
    if (mounted) widget.onHome();
  }

  @override
  void dispose() {
    _show.dispose();
    _pop.dispose();
    _leave.dispose();
    super.dispose();
  }

  /// 0 to 1 for the part that starts at [from] seconds.
  double _part(double from, [double length = .5]) =>
      Curves.easeOutCubic.transform(
        ((_show.value * 3.6 - from) / length).clamp(0, 1),
      ) *
      (1 - _gone);

  double get _gone => Curves.easeInCubic.transform(_leave.value);

  @override
  Widget build(BuildContext context) {
    final result = widget.result, me = widget.me;
    final (title, colour) = result.winner == null
        ? (context.text.draw, FbdColors.disabledText)
        : !widget.isMine
        ? (nameUpperCase(widget.clubs[result.winner]!.name), FbdColors.tierGold)
        : result.winner == me
        ? (context.text.youWin, FbdColors.tierGold)
        : (context.text.youLose, FbdColors.accent);
    return Scaffold(
      backgroundColor: FbdColors.paper,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _show.value = 1,
        child: TableView(
          builder: (context, size) => AnimatedBuilder(
            animation: Listenable.merge([_show, _pop, _leave]),
            builder: (context, _) {
              final away = size.width + 40;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The board of the match stays where it was.
                  Transform.translate(
                    offset: Offset(0, -ScoreBoard.height * 1.4 * _gone),
                    child: SizedBox(height: ScoreBoard.height, child: _board()),
                  ),
                  _penalties(),
                  // The words, without a box, in from the right.
                  Transform.translate(
                    offset: Offset(away * (1 - _part(.2)), 0),
                    child: SizedBox(
                      height: 58,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            style: outlined(
                              FbdText.titleL.copyWith(
                                fontSize: 46,
                                height: 1,
                                color: colour,
                              ),
                              width: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (result.star case final star?)
                    Transform.translate(
                      offset: Offset(-away * (1 - _part(.9)), 0),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _star(star, context.text),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: CustomPaint(
                        painter: _Stats(
                          result,
                          me,
                          context.text,
                          Directionality.of(context),
                          [
                            for (var i = 0; i < 5; i++)
                              away * (1 - _part(2 + i * .12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(-away * _gone, 0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final side in [me, me.other])
                            Expanded(
                              child: ScorerList(
                                goals: [
                                  for (final e in result.events)
                                    if (e.type == MatchEventType.goal &&
                                        e.side == side)
                                      e,
                                ],
                                players: widget.players,
                                color: side == me
                                    ? FbdColors.ink
                                    : FbdColors.accent,
                                alignEnd: side != me,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (widget.gift != null) ...[
                    _gift(context),
                    const SizedBox(height: 16),
                  ],
                  Transform.translate(
                    offset: Offset(0, 120 * (1 - _part(2.8))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: FbdButton(
                              widget.gift != null
                                  ? StoryWords.of(context).toMenu
                                  : widget.onAgain == null
                                  ? context.text.close
                                  : context.text.home,
                              style: FbdButtonStyle.secondary,
                              onPressed: _home,
                            ),
                          ),
                          if (widget.onAgain case final onAgain?)
                            Expanded(
                              child: FbdButton(
                                context.text.rematch,
                                icon: const FbdIcon(
                                  'play',
                                  size: 40,
                                  color: FbdColors.paper,
                                ),
                                onPressed: onAgain,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The place of the gift, and the pack that pops up in it.
  Widget _gift(BuildContext context) {
    const height = 118.0;
    final t = _pop.value;
    final size = t == 0 ? 0.0 : Curves.elasticOut.transform(t);
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 30,
            bottom: 14,
            child: Transform.translate(
              offset: Offset(
                (MediaQuery.sizeOf(context).width + 40) * (1 - _part(2.6)),
                0,
              ),
              child: CustomPaint(
                painter: const SlabPainter(FbdColors.ink, lip: 0),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.only(left: 130, right: 20),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      StoryWords.of(context).gift,
                      style: FbdText.titleL.copyWith(
                        height: 1.2,
                        color: FbdColors.coinLight,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (t > 0 && t < 1)
            Positioned.fill(
              child: CustomPaint(
                painter: PackBurst(const Offset(82, height / 2), t, 78),
              ),
            ),
          Positioned(
            left: 82 - height * PackView.aspectRatio / 2,
            top: 0,
            height: height,
            child: Transform.rotate(
              angle: -.08 * (1 - _gone),
              child: Transform.scale(
                scale: size,
                child: Halo(
                  key: widget.giftKey,
                  color: FbdColors.ink,
                  child: PackView(color: rarityColor(Rarity.common)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The match board with the final score.
  Widget _board() {
    final r = widget.result, me = widget.me;
    return ScoreBoard(
      left: widget.clubs[me]!,
      right: widget.clubs[me.other]!,
      children: [
        Positioned(
          top: 22,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, side) in [me, me.other].indexed) ...[
                if (i == 1)
                  Text(
                    '–',
                    style: FbdText.titleM.copyWith(color: FbdColors.paper),
                  ),
                SizedBox(
                  width: 54,
                  child: Center(
                    // As large as at the final whistle: the leader's grows.
                    child: OutlinedNumber(
                      '${r.goals(side)}',
                      size:
                          46 *
                          (1 +
                              .12 *
                                  (r.goals(side) - r.goals(side.other)).clamp(
                                    0,
                                    3,
                                  )),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// After a shoot-out, its score in gold under the board.
  Widget _penalties() {
    final r = widget.result, me = widget.me;
    if (r.penalties.isEmpty) return const SizedBox(height: 6);
    return Center(
      child: Text(
        '${context.text.penaltiesShort} ${r.penaltyGoals(me)}–${r.penaltyGoals(me.other)}',
        style: outlined(
          FbdText.titleM.copyWith(fontSize: 20, color: FbdColors.tierGold),
          width: 5,
        ),
      ),
    );
  }

  /// The man of the match: his card sticks out of an ink bar, his rating in
  /// the red medallion and what he did as objects with their counts.
  Widget _star(StarPlayer star, AppText text) {
    final card = widget.players[star.id];
    final kit = Kit.of(widget.clubs[star.side]!);
    final feats = [
      (_Feat.goal, star.goals),
      (_Feat.assist, star.assists),
      (_Feat.save, star.saves),
      (_Feat.tackle, star.tackles),
    ].where((f) => f.$2 > 0).take(3).toList();
    final cardSize = SquadCard.size * 1.2;
    return SizedBox(
      height: cardSize.height + 8,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 30,
            right: 0,
            top: cardSize.height / 2 - 34,
            height: 68,
            child: const InkBar(),
          ),
          Positioned(
            left: 0,
            top: 4,
            child: Halo(
              color: FbdColors.ink,
              child: SizedBox.fromSize(
                size: cardSize,
                child: FittedBox(
                  child: SizedBox.fromSize(
                    size: SquadCard.size,
                    child: card == null
                        ? KeeperSquadCard(
                            kit: kit,
                            look: star.side == widget.me ? widget.keeper : null,
                          )
                        : SquadCard(card, kit: kit),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: cardSize.width + 18,
            top: cardSize.height / 2 - 52,
            width: 76,
            height: 76,
            child: CustomPaint(
              painter: const MedalPainter(),
              child: Center(
                child: OutlinedNumber(
                  star.rating.toStringAsFixed(1),
                  size: 26,
                  outline: 7,
                ),
              ),
            ),
          ),
          Positioned(
            left: cardSize.width + 100,
            right: 10,
            top: cardSize.height / 2 - 34,
            height: 68,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text.manOfTheMatch,
                    style: FbdText.labelS.copyWith(
                      color: FbdColors.disabledText,
                    ),
                  ),
                ),
                Row(
                  spacing: 10,
                  children: [
                    for (final (i, (feat, count)) in feats.indexed)
                      Transform.scale(
                        scale: _part(1.5 + i * .16, .3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 3,
                          children: [
                            CustomPaint(
                              size: const Size(22, 22),
                              painter: _FeatIcon(feat),
                            ),
                            PlainNumber('$count', size: 22),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _Feat { goal, assist, tackle, save }

/// A goal is a ball, an assist a boot, a ball won a shield, a save a glove.
class _FeatIcon extends CustomPainter {
  const _FeatIcon(this.feat);
  final _Feat feat;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (feat == _Feat.goal) return paintBall(canvas, c, size.width / 2, .3);
    final ink = Paint()..color = FbdColors.paper;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(size.width / 24);
    final path = Path();
    switch (feat) {
      case _Feat.assist:
        path
          ..moveTo(-12, -10)
          ..lineTo(-3, -10)
          ..lineTo(0, -3)
          ..quadraticBezierTo(11, -1, 12, 6)
          ..lineTo(-12, 6)
          ..close();
        for (final x in [-9.0, -3.0, 4.0, 9.0]) {
          path.addRect(Rect.fromLTWH(x - 1.5, 7, 3, 4));
        }
      case _Feat.tackle:
        path
          ..moveTo(0, -12)
          ..quadraticBezierTo(6, -8, 11, -8)
          ..quadraticBezierTo(11, 7, 0, 13)
          ..quadraticBezierTo(-11, 7, -11, -8)
          ..quadraticBezierTo(-6, -8, 0, -12)
          ..close();
      case _Feat.save:
        path.addRRect(RRect.fromLTRBR(-9, -2, 8, 12, const Radius.circular(4)));
        for (var i = 0; i < 4; i++) {
          path.addRRect(
            RRect.fromLTRBR(
              -9 + i * 4.4,
              -12 + (i - 1.5).abs() * 1.6,
              -5.3 + i * 4.4,
              1,
              const Radius.circular(1.8),
            ),
          );
        }
        path.addOval(
          Rect.fromCenter(center: const Offset(10, 3), width: 6, height: 12),
        );
      case _Feat.goal:
    }
    canvas.drawPath(path, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FeatIcon old) => old.feat != feat;
}

class _Stats extends CustomPainter {
  const _Stats(this.result, this.me, this.text, this.direction, this.rows);

  final MatchResult result;
  final Side me;
  final AppText text;
  final TextDirection direction;

  /// How far each row still is to the right.
  final List<double> rows;

  @override
  void paint(Canvas canvas, Size size) => paintStats(
    canvas,
    Offset.zero & Size(size.width, min(size.height, 5 * 52)),
    result,
    me,
    text,
    direction,
    rows: 5,
    shift: (i) => rows[i],
  );

  @override
  bool shouldRepaint(_Stats old) => true;
}
