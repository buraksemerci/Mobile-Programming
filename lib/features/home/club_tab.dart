import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../core/models/match_record.dart';
import '../../services/game_store.dart';
import '../team/club_screen.dart';

/// T1 · my club and its record.
class ClubTab extends StatelessWidget {
  const ClubTab({super.key, required this.store});

  final GameStore store;

  @override
  Widget build(BuildContext context) {
    final club = store.club!;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SizedBox(height: 200, child: ClubCrest(club)),
        const SizedBox(height: 20),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            nameUpperCase(club.name),
            style: FbdText.titleL.copyWith(color: FbdColors.ink),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          spacing: 8,
          children: [
            _tile(store.matches.length, 'Played', isFilled: true),
            _tile(store.count(Outcome.win), 'Won'),
            _tile(store.count(Outcome.draw), 'Drawn'),
            _tile(store.count(Outcome.loss), 'Lost'),
          ],
        ),
        const SizedBox(height: 24),
        FbdButton(
          'Edit club',
          style: FbdButtonStyle.tertiary,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (context) => ClubScreen(
                club: club,
                onSaved: (club) {
                  store.saveClub(club);
                  Navigator.pop(context);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tile(int count, String label, {bool isFilled = false}) {
    final color = isFilled ? FbdColors.paper : FbdColors.ink;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isFilled ? FbdColors.ink : FbdColors.raised,
          border: Border.all(color: FbdColors.ink, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text('$count', style: FbdText.titleL.copyWith(color: color)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label.toUpperCase(),
                style: FbdText.labelS.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
