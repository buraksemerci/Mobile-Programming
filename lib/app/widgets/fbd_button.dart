import 'dart:math';

import 'package:flutter/material.dart';

import '../haptics.dart';
import '../theme.dart';
import 'halo.dart';

enum FbdButtonStyle { primary, secondary, tertiary }

/// Button of the design system: a block of one colour without a frame, an
/// outlined word in the middle and, if given, an object sticking out at the
/// left with the button's colour round it. It goes down a little when
/// pressed. Disabled when [onPressed] is null.
class FbdButton extends StatefulWidget {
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
  State<FbdButton> createState() => _FbdButtonState();
}

class _FbdButtonState extends State<FbdButton> {
  bool _isDown = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;
    final fill = switch (widget.style) {
      _ when !isEnabled => FbdColors.disabledFill,
      FbdButtonStyle.primary => FbdColors.accent,
      FbdButtonStyle.secondary || FbdButtonStyle.tertiary => FbdColors.ink,
    };
    final foreground = isEnabled ? FbdColors.paper : FbdColors.disabledText;
    final isTurkish =
        Localizations.maybeLocaleOf(context)?.languageCode == 'tr';
    final word = isTurkish
        ? nameUpperCase(widget.label)
        : widget.label.toUpperCase();
    final side = widget.icon == null ? 12.0 : 44.0;

    return Semantics(
      button: true,
      enabled: isEnabled,
      label: widget.semanticsLabel ?? widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: isEnabled ? (_) => setState(() => _isDown = true) : null,
        onTapCancel: () => setState(() => _isDown = false),
        onTapUp: (_) => setState(() => _isDown = false),
        onTap: isEnabled
            ? () {
                Haptics.select();
                widget.onPressed!();
              }
            : null,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 90),
          offset: Offset(0, _isDown ? .05 : 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Positioned.fill(child: ColoredBox(color: fill)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: side, vertical: 8),
                  child: Center(
                    heightFactor: 1,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        word,
                        maxLines: 1,
                        style: outlined(
                          FbdText.titleM.copyWith(
                            fontSize: 20,
                            height: 1.2,
                            color: foreground,
                          ),
                          width: isEnabled ? 5 : 0,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.icon case final icon?)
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
