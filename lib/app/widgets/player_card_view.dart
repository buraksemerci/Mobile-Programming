import 'package:flutter/material.dart';

import '../../core/models/player_card.dart';
import '../text.dart';
import '../theme.dart';
import 'card_finish.dart';
import 'player_portrait.dart';

extension CardTierLook on CardTier {
  Color get color => switch (this) {
    CardTier.gold => FbdColors.tierGold,
    CardTier.silver => FbdColors.tierSilver,
    CardTier.bronze => FbdColors.tierBronze,
  };
}

/// The large player card of the draft screen.
class PlayerCardView extends StatelessWidget {
  const PlayerCardView(this.card, {super.key, this.kit = Kit.unsigned});

  final PlayerCard card;
  final Kit kit;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '${card.name}, ${card.position.label}, overall ${card.overall}, '
        '${card.style.label}, attack ${card.atk}, passing ${card.pas}, '
        'defence ${card.def}',
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: FbdColors.raised,
        border: Border.all(color: FbdColors.ink, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 199,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 140,
                    child: CustomPaint(
                      painter: const CardPaper(FbdColors.raised),
                      child: _info(context.text),
                    ),
                  ),
                  Expanded(child: _portrait()),
                ],
              ),
            ),
            _nameBand(context.text),
          ],
        ),
      ),
    ),
  );

  Widget _info(AppText text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          '${card.overall}',
          style: FbdText.rating.copyWith(color: FbdColors.ink),
        ),
        Text(
          card.position.label,
          style: FbdText.titleL.copyWith(color: FbdColors.ink),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(color: FbdColors.accent, width: 1.5),
          ),
          child: Text(
            text.style(card.style),
            style: FbdText.labelM.copyWith(color: FbdColors.accent),
          ),
        ),
      ],
    ),
  );

  Widget _portrait() => ClipRect(
    child: CustomPaint(
      painter: CardFoil(card.tier.color),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            bottom: -2,
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: PlayerPortrait(card, kit: kit, width: 176),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _nameBand(AppText text) => CustomPaint(
    painter: const CardPaper(FbdColors.ink),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              nameUpperCase(card.name),
              style: FbdText.titleL.copyWith(color: FbdColors.paper),
            ),
          ),
          Text(
            '${text.attackShort} ${card.atk} · ${text.passShort} ${card.pas} · '
            '${text.defenceShort} ${card.def}',
            style: FbdText.labelM.copyWith(color: FbdColors.paper),
          ),
        ],
      ),
    ),
  );
}
