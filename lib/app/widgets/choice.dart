import 'package:flutter/material.dart';

import '../haptics.dart';
import '../theme.dart';
import 'halo.dart';

/// One of several options next to each other: blocks of one colour without a
/// frame; the chosen one is ink, with its word outlined.
class Choice extends StatelessWidget {
  const Choice(
    this.label, {
    super.key,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: isSelected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              Haptics.select();
              onTap!();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        color: isSelected ? FbdColors.ink : FbdColors.sunken,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: isSelected
                  ? outlined(
                      FbdText.titleM.copyWith(
                        fontSize: 19,
                        color: FbdColors.paper,
                      ),
                      width: 5,
                    )
                  : FbdText.titleM.copyWith(
                      fontSize: 19,
                      color: FbdColors.textSecondary,
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}
