import 'package:flutter/material.dart';

import '../../core/models/keeper.dart';
import '../../core/models/player_card.dart';
import '../theme.dart';
import 'card_finish.dart';
import 'player_card_view.dart';
import 'player_portrait.dart';

/// A signed player as a small card in a club's fan.
///
/// Overall and position sit on the left of the outer end, the one part the
/// next card and the crest never cover.
class SquadCard extends StatelessWidget {
  const SquadCard(
    this.card, {
    super.key,
    this.kit = Kit.unsigned,
    this.infoAtBottom = false,
    this.tired,
  });

  static const size = Size(62, 106);
  static const _infoHeight = 30.0;

  final PlayerCard card;
  final Kit kit;
  final bool infoAtBottom;

  /// Points lost to tiredness, with a bar for the strength that is left; null
  /// before anyone has played.
  final double? tired;

  int get _overall => card.overall - (tired ?? 0).round();

  @override
  Widget build(BuildContext context) => _SmallCard(
    semanticsLabel: '${card.name}, ${card.position.label}, $_overall',
    overall: _overall,
    tired: tired,
    position: card.position.label,
    color: card.tier.color,
    portrait: PlayerPortrait(card, kit: kit, width: 66),
    infoAtBottom: infoAtBottom,
  );
}

/// The goalkeeper as a small card, next to the signed players.
class KeeperSquadCard extends StatelessWidget {
  const KeeperSquadCard({super.key, required this.kit, this.look});

  final Kit kit;

  /// My own keeper; null for the one of another club.
  final KeeperLook? look;

  @override
  Widget build(BuildContext context) => _SmallCard(
    semanticsLabel: '${look?.name ?? Keeper.name}, GK, ${Keeper.overall}',
    overall: Keeper.overall,
    position: 'GK',
    color: FbdColors.tierSilver,
    portrait: KeeperPortrait(kit: kit, width: 66, face: look?.face),
    infoAtBottom: false,
  );
}

class _SmallCard extends StatelessWidget {
  const _SmallCard({
    required this.semanticsLabel,
    required this.overall,
    required this.position,
    required this.color,
    required this.portrait,
    required this.infoAtBottom,
    this.tired,
  });

  final String semanticsLabel;
  final int overall;
  final String position;
  final Color color;
  final Widget portrait;
  final bool infoAtBottom;
  final double? tired;

  @override
  Widget build(BuildContext context) {
    final children = [
      _info(),
      Expanded(child: _portrait()),
      if (tired case final tired?) _strength(tired),
    ];
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: FbdColors.ink, width: 2),
        ),
        child: CustomPaint(
          painter: CardFoil(color),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: infoAtBottom ? children.reversed.toList() : children,
          ),
        ),
      ),
    );
  }

  Widget _info() => CustomPaint(
    painter: const CardPaper(FbdColors.raised),
    child: Container(
      height: SquadCard._infoHeight,
      padding: const EdgeInsets.only(left: 5),
      child: Row(
        spacing: 2,
        children: [
          Text(
            '$overall',
            style: FbdText.titleM.copyWith(
              fontSize: 19,
              letterSpacing: 0,
              color: FbdColors.ink,
            ),
          ),
          Text(
            position,
            style: FbdText.labelS.copyWith(
              fontSize: 10,
              letterSpacing: -0.3,
              color: FbdColors.accent,
            ),
          ),
        ],
      ),
    ),
  );

  /// Points after which nothing is left (see tiredPoints).
  static const _allStrength = 20;

  Widget _strength(double tired) => Container(
    height: 12,
    padding: const EdgeInsets.all(3),
    color: FbdColors.ink,
    alignment: Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: (1 - tired / _allStrength).clamp(0, 1),
      child: ColoredBox(
        color: tired > 10
            ? FbdColors.accent
            : tired > 0
            ? FbdColors.coinLight
            : FbdColors.paper,
        child: const SizedBox.expand(),
      ),
    ),
  );

  Widget _portrait() => ClipRect(
    child: OverflowBox(
      alignment: Alignment.topCenter,
      maxWidth: double.infinity,
      maxHeight: double.infinity,
      // Moved left, where the next card of the fan does not cover the face.
      child: Padding(
        padding: const EdgeInsets.only(top: 4, right: 20),
        child: portrait,
      ),
    ),
  );
}
