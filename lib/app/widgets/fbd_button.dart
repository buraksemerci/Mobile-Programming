import 'package:flutter/material.dart';

import '../theme.dart';

enum FbdButtonStyle { primary, secondary, tertiary }

/// Button of the design system; disabled when [onPressed] is null.
class FbdButton extends StatelessWidget {
  const FbdButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.style = FbdButtonStyle.primary,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final FbdButtonStyle style;

  /// Read aloud instead of [label] when that is only a symbol.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;
    final isOutlined = style == FbdButtonStyle.tertiary;
    final fill = switch (style) {
      FbdButtonStyle.tertiary => FbdColors.raised,
      _ when !isEnabled => FbdColors.disabledFill,
      FbdButtonStyle.primary => FbdColors.accent,
      FbdButtonStyle.secondary => FbdColors.ink,
    };
    final foreground = !isEnabled
        ? FbdColors.disabledText
        : isOutlined
        ? FbdColors.ink
        : FbdColors.paper;

    return Semantics(
      button: true,
      enabled: isEnabled,
      child: Material(
        color: fill,
        shape: isOutlined
            ? Border.all(color: foreground, width: 2)
            : const RoundedRectangleBorder(),
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    semanticsLabel: semanticsLabel,
                    maxLines: 1,
                    style: FbdText.button.copyWith(color: foreground),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
