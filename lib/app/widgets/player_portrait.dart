import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/models/club.dart';
import '../../core/models/player_card.dart';
import '../theme.dart';

/// Shirt colours of a portrait. Unsigned players wear grey.
class Kit {
  const Kit(this.primary, this.secondary);

  final Color primary;
  final Color secondary;

  static const unsigned = Kit(Color(0xFF6B7680), FbdColors.paper);

  Kit.of(Club club)
    : this(Color(club.crest.kit.primary), Color(club.crest.kit.secondary));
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
    return _Portrait('p00$number', kit: kit, width: width);
  }
}

class KeeperPortrait extends StatelessWidget {
  const KeeperPortrait({
    super.key,
    required this.kit,
    required this.width,
    this.face,
  });

  final Kit kit;
  final double width;

  /// One of the drawn faces; null for the keeper every other club has.
  final String? face;

  @override
  Widget build(BuildContext context) =>
      _Portrait(face ?? 'keeper', kit: kit, width: width);
}

class _Portrait extends StatelessWidget {
  const _Portrait(this.name, {required this.kit, required this.width});

  final String name;
  final Kit kit;
  final double width;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/portraits/$name.svg',
    width: width,
    fit: BoxFit.fitWidth,
    colorMapper: KitMapper(kit.primary, kit.secondary),
    excludeFromSemantics: true,
  );
}

/// Swaps the two marker colours that the shirt layers use in the SVG files.
class KitMapper extends ColorMapper {
  const KitMapper(this.primary, this.secondary);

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
      other is KitMapper &&
      other.primary == primary &&
      other.secondary == secondary;

  @override
  int get hashCode => Object.hash(primary, secondary);
}
