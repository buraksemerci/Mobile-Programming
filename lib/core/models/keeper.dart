/// Every club has the same goalkeeper; only the boosts differ.
abstract final class Keeper {
  static const name = 'Mert Aksoy';
  static const overall = 74;
}

/// The keeper of the player: a name and one of the drawn faces.
class KeeperLook {
  const KeeperLook({this.name = '', this.face = 'keeper'});

  KeeperLook.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      face = json['face'] as String;

  static const minNameLength = 3, maxNameLength = 16;

  final String name, face;

  bool get isValid => name.trim().length >= minNameLength;

  Map<String, dynamic> toJson() => {'name': name, 'face': face};
}
