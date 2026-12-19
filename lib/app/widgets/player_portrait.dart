import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/models/player_card.dart';
import '../theme.dart';

/// Shirt colours of a portrait. Unsigned players wear grey.
class Kit {
  const Kit(this.primary, this.secondary);

  final Color primary;
  final Color secondary;

  static const unsigned = Kit(Color(0xFF6B7680), FbdColors.paper);
  static const royalWhite = Kit(Color(0xFF2851A3), FbdColors.raised);
  static const navyRed = Kit(FbdColors.ink, FbdColors.accent);
}

/// Six portraits are drawn; the other players share them, always the same one.
class PlayerPortrait extends StatelessWidget {
  const PlayerPortrait(
    this.card, {
    super.key,
    this.kit = Kit.unsigned,
    required this.width,
  });

  static const _drawn = 6;

  final PlayerCard card;
  final Kit kit;
  final double width;

  @override
  Widget build(BuildContext context) {
    final number = (int.parse(card.id.substring(1)) - 1) % _drawn + 1;
    return SvgPicture.asset(
      'assets/portraits/p00$number.svg',
      width: width,
      fit: BoxFit.fitWidth,
      colorMapper: _KitMapper(kit.primary, kit.secondary),
      excludeFromSemantics: true,
    );
  }
}

/// Swaps the two marker colours that the shirt layers use in the SVG files.
class _KitMapper extends ColorMapper {
  const _KitMapper(this.primary, this.secondary);

  static const _primaryMarker = Color(0xFF6B7680);
  static const _secondaryMarker = Color(0xFF6B7681);

  final Color primary;
  final Color secondary;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) => color == _primaryMarker
      ? primary
      : color == _secondaryMarker
      ? secondary
      : color;

  @override
  bool operator ==(Object other) =>
      other is _KitMapper &&
      other.primary == primary &&
      other.secondary == secondary;

  @override
  int get hashCode => Object.hash(primary, secondary);
}
