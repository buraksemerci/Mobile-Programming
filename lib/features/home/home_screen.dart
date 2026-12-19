import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../services/game_store.dart';
import 'club_tab.dart';
import 'matches_tab.dart';
import 'play_tab.dart';
import 'rules_tab.dart';

enum HomeTab {
  play('Play'),
  club('Club'),
  matches('Matches'),
  rules('Rules');

  const HomeTab(this.label);
  final String label;
}

/// The main menu: four tabs over a bottom bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.onPlay,
    required this.onFriend,
    required this.onTutorial,
  });

  final GameStore store;

  /// Opens a match; completes when the player is back.
  final Future<void> Function() onPlay;

  /// Null while playing online is not set up.
  final VoidCallback? onFriend;
  final VoidCallback onTutorial;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeTab _tab = HomeTab.play;

  void _open(HomeTab tab) {
    HapticFeedback.selectionClick();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) => switch (_tab) {
            HomeTab.play => PlayTab(
              store: widget.store,
              onPlay: widget.onPlay,
              onFriend: widget.onFriend,
              onClub: () => _open(HomeTab.club),
            ),
            HomeTab.club => ClubTab(store: widget.store),
            HomeTab.matches => MatchesTab(store: widget.store),
            HomeTab.rules => RulesTab(onTutorial: widget.onTutorial),
          },
        ),
      ),
      bottomNavigationBar: _bar(context),
    ),
  );

  Widget _bar(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: FbdColors.raised,
      border: Border(top: BorderSide(color: FbdColors.ink, width: 2)),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(
          children: [
            for (final tab in HomeTab.values) Expanded(child: _item(tab)),
          ],
        ),
      ),
    ),
  );

  Widget _item(HomeTab tab) {
    final isActive = tab == _tab;
    final color = isActive ? FbdColors.paper : FbdColors.textSecondary;
    return Semantics(
      button: true,
      selected: isActive,
      child: Material(
        color: isActive ? FbdColors.ink : FbdColors.raised,
        child: InkWell(
          onTap: () => _open(tab),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                FbdIcon(tab.name, color: color),
                Text(
                  tab.label.toUpperCase(),
                  style: FbdText.labelS.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
