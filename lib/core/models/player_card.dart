/// Part of the pitch a position belongs to, ordered from back to front.
enum PitchLine { defence, midfield, attack }

enum Position {
  cb('CB', PitchLine.defence),
  fb('FB', PitchLine.defence),
  dm('DM', PitchLine.midfield),
  am('AM', PitchLine.midfield),
  wg('WG', PitchLine.attack),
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

/// Strength band, also the card colour in the design system.
enum CardTier { gold, silver, bronze }

class PlayerCard {
  const PlayerCard({
    required this.id,
    required this.name,
    required this.position,
    required this.style,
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
    overall: json['overall'] as int,
    def: json['def'] as int,
    atk: json['atk'] as int,
    pas: json['pas'] as int,
  );

  final String id;
  final String name;
  final Position position;
  final PlayStyle style;
  final int overall;
  final int def;
  final int atk;
  final int pas;

  CardTier get tier => overall >= 85
      ? CardTier.gold
      : overall >= 75
      ? CardTier.silver
      : CardTier.bronze;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'position': position.name,
    'style': style.name,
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
