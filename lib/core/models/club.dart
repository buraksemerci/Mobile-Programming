import 'dart:math';

enum CrestShape { shield, classic, round, diamond, banner }

enum CrestPattern { solid, halves, stripes, sash }

enum CrestIcon { star, castle, crown, ball, sun, waves, chevrons, bolt }

/// The two colours of a club, used on its crest and shirts.
enum ClubKit {
  navyRed(0xFF14293A, 0xFFB92D23),
  royalWhite(0xFF2851A3, 0xFFFAF6EC),
  claretSky(0xFF6E1F2E, 0xFF8FB8D8),
  blackWhite(0xFF151515, 0xFFFAF6EC),
  orangeNavy(0xFFE0682B, 0xFF14293A),
  tealGold(0xFF1E6B6B, 0xFFD9A421),
  forestCream(0xFF1F4D3A, 0xFFF3ECD9),
  purpleGold(0xFF4B2C6B, 0xFFD9A421),
  yellowBlack(0xFFE8C02A, 0xFF151515),
  redWhite(0xFFC8322A, 0xFFFAF6EC);

  const ClubKit(this.primary, this.secondary);

  /// ARGB colours.
  final int primary;
  final int secondary;
}

/// The parts of a crest, apart from the club code written on it.
class CrestDesign {
  const CrestDesign(this.shape, this.pattern, this.kit, this.icon);

  factory CrestDesign.fromJson(Map<String, dynamic> json) => CrestDesign(
    CrestShape.values.byName(json['shape'] as String),
    CrestPattern.values.byName(json['pattern'] as String),
    ClubKit.values.byName(json['kit'] as String),
    CrestIcon.values.byName(json['icon'] as String),
  );

  /// Each of the four parts at random.
  factory CrestDesign.random(Random random) {
    T pick<T>(List<T> values) => values[random.nextInt(values.length)];
    return CrestDesign(
      pick(CrestShape.values),
      pick(CrestPattern.values),
      pick(ClubKit.values),
      pick(CrestIcon.values),
    );
  }

  final CrestShape shape;
  final CrestPattern pattern;
  final ClubKit kit;
  final CrestIcon icon;

  /// The same crest with the given parts changed.
  CrestDesign copyWith({
    CrestShape? shape,
    CrestPattern? pattern,
    ClubKit? kit,
    CrestIcon? icon,
  }) => CrestDesign(
    shape ?? this.shape,
    pattern ?? this.pattern,
    kit ?? this.kit,
    icon ?? this.icon,
  );

  Map<String, dynamic> toJson() => {
    'shape': shape.name,
    'pattern': pattern.name,
    'kit': kit.name,
    'icon': icon.name,
  };

  @override
  bool operator ==(Object other) =>
      other is CrestDesign &&
      other.shape == shape &&
      other.pattern == pattern &&
      other.kit == kit &&
      other.icon == icon;

  @override
  int get hashCode => Object.hash(shape, pattern, kit, icon);
}

class Club {
  const Club({
    required this.name,
    required this.code,
    required this.crest,
    this.pitch = 0,
  });

  factory Club.fromJson(Map<String, dynamic> json) => Club(
    name: json['name'] as String,
    code: json['code'] as String,
    crest: CrestDesign.fromJson(
      Map<String, dynamic>.from(json['crest'] as Map),
    ),
    pitch: json['pitch'] as int? ?? 0,
  );

  static const minNameLength = 3;
  static const maxNameLength = 20;
  static const minCodeLength = 2;
  static const maxCodeLength = 4;

  final String name;

  /// Two to four capital letters, shown on the crest and the scoreboard.
  final String code;
  final CrestDesign crest;

  /// The grass the club plays on, an index of the pitch themes.
  final int pitch;

  Club withPitch(int pitch) =>
      Club(name: name, code: code, crest: crest, pitch: pitch);

  Map<String, dynamic> toJson() => {
    'name': name,
    'code': code,
    'crest': crest.toJson(),
    'pitch': pitch,
  };
}

/// Ready-made crests to choose from when founding a club.
const starterCrests = [
  CrestDesign(
    CrestShape.shield,
    CrestPattern.halves,
    ClubKit.navyRed,
    CrestIcon.star,
  ),
  CrestDesign(
    CrestShape.round,
    CrestPattern.stripes,
    ClubKit.blackWhite,
    CrestIcon.ball,
  ),
  CrestDesign(
    CrestShape.shield,
    CrestPattern.sash,
    ClubKit.claretSky,
    CrestIcon.crown,
  ),
  CrestDesign(
    CrestShape.classic,
    CrestPattern.stripes,
    ClubKit.forestCream,
    CrestIcon.castle,
  ),
  CrestDesign(
    CrestShape.diamond,
    CrestPattern.halves,
    ClubKit.orangeNavy,
    CrestIcon.sun,
  ),
  CrestDesign(
    CrestShape.banner,
    CrestPattern.solid,
    ClubKit.tealGold,
    CrestIcon.waves,
  ),
];

/// Clubs the bot plays for.
const botClubs = [
  Club(
    name: 'Yıldız Akıncılar',
    code: 'YLD',
    crest: CrestDesign(
      CrestShape.classic,
      CrestPattern.sash,
      ClubKit.royalWhite,
      CrestIcon.chevrons,
    ),
  ),
  Club(
    name: 'Mavi Martı SK',
    code: 'MVM',
    crest: CrestDesign(
      CrestShape.banner,
      CrestPattern.halves,
      ClubKit.royalWhite,
      CrestIcon.waves,
    ),
  ),
  Club(
    name: 'Taşhan Atlıları',
    code: 'TSH',
    crest: CrestDesign(
      CrestShape.round,
      CrestPattern.halves,
      ClubKit.purpleGold,
      CrestIcon.crown,
    ),
  ),
  Club(
    name: 'Bozkır Yıldızı',
    code: 'BZK',
    crest: CrestDesign(
      CrestShape.shield,
      CrestPattern.stripes,
      ClubKit.yellowBlack,
      CrestIcon.bolt,
    ),
  ),
  Club(
    name: 'Çınar Gençlik',
    code: 'ÇNR',
    crest: CrestDesign(
      CrestShape.classic,
      CrestPattern.stripes,
      ClubKit.forestCream,
      CrestIcon.castle,
    ),
  ),
  Club(
    name: 'Liman Rüzgarı FK',
    code: 'LMR',
    crest: CrestDesign(
      CrestShape.banner,
      CrestPattern.stripes,
      ClubKit.redWhite,
      CrestIcon.star,
    ),
  ),
];
