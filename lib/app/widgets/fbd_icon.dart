import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

/// Interface icon from `assets/icons`.
class FbdIcon extends StatelessWidget {
  const FbdIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color = FbdColors.ink,
  });

  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/$name.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

/// [FbdIcon] with a 48 px touch target.
class FbdIconButton extends StatelessWidget {
  const FbdIconButton(
    this.name, {
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String name;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      IconButton(tooltip: label, onPressed: onPressed, icon: FbdIcon(name));
}
