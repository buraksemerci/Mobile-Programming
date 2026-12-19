import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/club.dart';
import '../core/models/keeper_boost.dart';
import '../core/models/match_record.dart';

/// Everything this phone remembers: the club, the tutorial and past matches.
/// There is no account; the club is the player's identity.
class GameStore extends ChangeNotifier {
  GameStore(this._preferences)
    : _isTutorialDone = _preferences.getBool(_tutorialKey) ?? false {
    if (_preferences.getString(_clubKey) case final source?) {
      _club = Club.fromJson(jsonDecode(source) as Map<String, dynamic>);
    }
    _matches = [
      for (final source in _preferences.getStringList(_matchesKey) ?? const [])
        MatchRecord.fromJson(jsonDecode(source) as Map<String, dynamic>),
    ];
  }

  static const _tutorialKey = 'tutorialDone';
  static const _clubKey = 'club';
  static const _matchesKey = 'matches';

  final SharedPreferences _preferences;

  bool _isTutorialDone;
  Club? _club;
  late List<MatchRecord> _matches;

  bool get isTutorialDone => _isTutorialDone;
  Club? get club => _club;

  /// Newest first.
  List<MatchRecord> get matches => List.unmodifiable(_matches);

  /// The boosts taken into a match. Fixed until they can be chosen.
  List<String> get boostIds => [
    for (final boost in keeperBoosts.take(KeeperBoost.equippedCount)) boost.id,
  ];

  int count(Outcome outcome) =>
      _matches.where((match) => match.outcome == outcome).length;

  Future<void> finishTutorial() {
    _isTutorialDone = true;
    notifyListeners();
    return _preferences.setBool(_tutorialKey, true);
  }

  Future<void> saveClub(Club club) {
    _club = club;
    notifyListeners();
    return _preferences.setString(_clubKey, jsonEncode(club));
  }

  Future<void> addMatch(MatchRecord match) {
    _matches = [match, ..._matches];
    notifyListeners();
    return _preferences.setStringList(_matchesKey, [
      for (final match in _matches) jsonEncode(match),
    ]);
  }
}
