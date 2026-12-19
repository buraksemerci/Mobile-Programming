import 'package:flutter/material.dart';

import '../../core/models/player_card.dart';
import '../theme.dart';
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
  });

  static const size = Size(62, 106);
  static const _infoHeight = 30.0;

  final PlayerCard card;
  final Kit kit;
  final bool infoAtBottom;

  @override
  Widget build(BuildContext context) {
    final children = [_info(), Expanded(child: _portrait())];
    return Semantics(
      label: '${card.name}, ${card.position.label}, ${card.overall}',
      excludeSemantics: true,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: FbdColors.ink, width: 2),
        ),
        child: ColoredBox(
          color: card.tier.color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: infoAtBottom ? children.reversed.toList() : children,
          ),
        ),
      ),
    );
  }

  Widget _info() => Container(
    height: _infoHeight,
    color: FbdColors.raised,
    padding: const EdgeInsets.only(left: 5),
    child: Row(
      spacing: 2,
      children: [
        Text(
          '${card.overall}',
          style: FbdText.titleM.copyWith(
            fontSize: 19,
            letterSpacing: 0,
            color: FbdColors.ink,
          ),
        ),
        Text(
          card.position.label,
          style: FbdText.labelS.copyWith(
            fontSize: 10,
            letterSpacing: -0.3,
            color: FbdColors.accent,
          ),
        ),
      ],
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
        child: PlayerPortrait(card, kit: kit, width: 66),
      ),
    ),
  );
}
