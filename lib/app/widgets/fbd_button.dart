import 'dart:math';

import 'package:flutter/material.dart';

import '../haptics.dart';
import '../theme.dart';
import 'halo.dart';
import 'slab.dart';

enum FbdButtonStyle { primary, secondary, tertiary }

/// Button of the design system: a thick block of one colour (see [Slab]), an
/// outlined word in the middle and, if given, an object sticking out at the
/// left with the button's colour round it. It goes down a little when
/// pressed. Disabled when [onPressed] is null.
class FbdButton extends StatelessWidget {
  const FbdButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.style = FbdButtonStyle.primary,
    this.semanticsLabel,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;

  /// primary red, secondary and tertiary ink.
  final FbdButtonStyle style;

  /// Read aloud instead of [label] when that is only a symbol.
  final String? semanticsLabel;

  /// Sticks out of the top left corner.
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;
    final fill = switch (style) {
      _ when !isEnabled => FbdColors.disabledFill,
      FbdButtonStyle.primary => FbdColors.accent,
      FbdButtonStyle.secondary || FbdButtonStyle.tertiary => FbdColors.ink,
    };
    final foreground = isEnabled ? FbdColors.paper : FbdColors.disabledText;
    final isTurkish =
        Localizations.maybeLocaleOf(context)?.languageCode == 'tr';
    final word = isTurkish ? nameUpperCase(label) : label.toUpperCase();
    final side = icon == null ? 12.0 : 44.0;

    return Semantics(
      button: true,
      enabled: isEnabled,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      child: Pressable(
        onTap: isEnabled
            ? () {
                Haptics.select();
                onPressed!();
              }
            : null,
        builder: (context, isDown) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
          child: Slab(
            color: fill,
            isDown: isDown,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: side, vertical: 7),
                  child: Center(
                    heightFactor: 1,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        word,
                        maxLines: 1,
                        style: FbdText.titleM.copyWith(
                          fontSize: 20,
                          height: 1.2,
                          color: foreground,
                        ),
                      ),
                    ),
                  ),
                ),
                if (icon case final icon?)
                  Positioned(
                    left: 6,
                    top: -16,
                    child: Transform.rotate(
                      angle: -pi / 24,
                      child: Halo(color: fill, child: icon),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
