import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/pitch_theme.dart';
import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/choice.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../services/game_store.dart';

/// Language, vibration and the tutorial.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.store,
    required this.onTutorial,
  });

  final GameStore store;
  final VoidCallback onTutorial;

  /// Every language names itself, so it can be found in any other.
  static const _languages = {'tr': 'Türkçe', 'en': 'English'};

  @override
  Widget build(BuildContext context) => PaperScaffold(
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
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
            const SizedBox(height: 12),
            StageSlide(
              from: AxisDirection.up,
              delay: .05,
              child: InkTitle(context.text.settings),
            ),
            const SizedBox(height: 28),
            StageSlide(
              from: AxisDirection.left,
              delay: .1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label(context.text.language),
                  SizedBox(
                    height: 56,
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final MapEntry(key: code, value: name)
                            in _languages.entries)
                          Expanded(
                            child: Choice(
                              name,
                              isSelected:
                                  Localizations.localeOf(context)
                                      .languageCode ==
                                  code,
                              onTap: () {
                                Haptics.select();
                                store.saveLanguage(code);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            StageSlide(
              from: AxisDirection.right,
              delay: .15,
              child: Row(
                children: [
                  Expanded(child: _label(context.text.vibration)),
                  Semantics(
                    label: context.text.vibration,
                    child: Switch(
                      value: store.hasVibration,
                      activeTrackColor: FbdColors.ink,
                      onChanged: (isOn) => store.saveVibration(isOn: isOn),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            StageSlide(
              from: AxisDirection.left,
              delay: .2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label(context.text.pitch),
                  SizedBox(
                    height: 52,
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final theme in PitchTheme.values)
                          Expanded(child: _swatch(context, theme)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            StageSlide(
              from: AxisDirection.down,
              delay: .25,
              child: FbdButton(
                context.text.playTutorial,
                style: FbdButtonStyle.secondary,
                icon: const FbdIcon('rules', size: 40, color: FbdColors.paper),
                onPressed: onTutorial,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Two stripes of the grass; the chosen one has a thick frame.
  Widget _swatch(BuildContext context, PitchTheme theme) {
    final club = store.club;
    final isChosen = club != null && club.pitch == theme.index;
    return Semantics(
      button: true,
      selected: isChosen,
      label: '${context.text.pitch} ${theme.index + 1}',
      child: GestureDetector(
        onTap: club == null
            ? null
            : () {
                Haptics.select();
                store.saveClub(club.withPitch(theme.index));
              },
        // The chosen grass grows out of the row, wrapped in ink.
        child: AnimatedScale(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          scale: isChosen ? 1.14 : 1,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: isChosen
                  ? Border.all(color: FbdColors.ink, width: 4)
                  : null,
            ),
            child: Column(
              children: [
                Expanded(
                  child: ColoredBox(
                    color: theme.dark,
                    child: const SizedBox.expand(),
                  ),
                ),
                Expanded(
                  child: ColoredBox(
                    color: theme.light,
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: FbdText.bodyM.copyWith(color: FbdColors.ink)),
  );
}
