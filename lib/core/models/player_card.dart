/// Part of the pitch a position belongs to, ordered from back to front.
enum PitchLine { defence, midfield, attack }

enum Position {
  cb('CB', PitchLine.defence),
  lb('LB', PitchLine.defence),
  rb('RB', PitchLine.defence),
  cdm('CDM', PitchLine.midfield),
  cm('CM', PitchLine.midfield),
  cam('CAM', PitchLine.midfield),
  lw('LW', PitchLine.attack),
  rw('RW', PitchLine.attack),
  st('ST', PitchLine.attack);

  const Position(this.label, this.line);
  final String label;
  final PitchLine line;
}

enum PlayStyle {
  fast('Fast'),
  technical('Technical'),
  physical('Physical'),
  leader('Leader');

  const PlayStyle(this.label);
  final String label;

  /// Same styles fit together; a leader fits with everyone.
  bool fitsWith(PlayStyle other) =>
      this == other || this == leader || other == leader;
}

/// How rare a card is, also its colour in the design system. The bands overlap:
/// a good bronze is better than a weak silver, but never as good as a star.
enum CardTier { gold, silver, bronze }

class PlayerCard {
  const PlayerCard({
    required this.id,
    required this.name,
    required this.position,
    required this.style,
    required this.tier,
    required this.overall,
    required this.def,
    required this.atk,
    required this.pas,
  });

  factory PlayerCard.fromJson(Map<String, dynamic> json) => PlayerCard(
    id: json['id'] as String,
    name: json['name'] as String,
    position: Position.values.byName(json['position'] as String),
    style: PlayStyle.values.byName(json['style'] as String),
    tier: CardTier.values.byName(json['tier'] as String),
    overall: json['overall'] as int,
    def: json['def'] as int,
    atk: json['atk'] as int,
    pas: json['pas'] as int,
  );

  final String id;
  final String name;
  final Position position;
  final PlayStyle style;
  final CardTier tier;
  final int overall;
  final int def;
  final int atk;
  final int pas;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'position': position.name,
    'style': style.name,
    'tier': tier.name,
    'overall': overall,
    'def': def,
    'atk': atk,
    'pas': pas,
  };

  @override
  bool operator ==(Object other) => other is PlayerCard && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '$name ${position.label} $overall';
}
