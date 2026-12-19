import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import 'paper_card.dart';

/// T3 · the rules in a few numbers; the tutorial shows the rest.
class RulesTab extends StatelessWidget {
  const RulesTab({super.key, required this.onTutorial});

  final VoidCallback onTutorial;

  static const _rules = [
    ('30', 'Coins for the whole draft'),
    ('12', 'Cards, one at a time'),
    ('6', 'Players for each club'),
    ('5', 'Seconds to answer a bid'),
    ('0', 'Coins if nobody bids'),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      for (final (number, text) in _rules)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PaperCard(
            child: Row(
              children: [
                SizedBox(
                  width: 72,
                  child: Text(
                    number,
                    textAlign: TextAlign.center,
                    style: FbdText.titleL.copyWith(
                      fontSize: 44,
                      color: FbdColors.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: FbdText.bodyM.copyWith(color: FbdColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      FbdButton('Play the tutorial', onPressed: onTutorial),
    ],
  );
}
