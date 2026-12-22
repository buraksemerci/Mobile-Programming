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
    : _isTutorialDone = _preferences.getBool(_tutorialKey) ?? false,
      _language = _preferences.getString(_languageKey),
      _hasVibration = _preferences.getBool(_vibrationKey) ?? true,
      _boosts = _preferences.getStringList(_boostsKey) ?? const [] {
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
  static const _languageKey = 'language';
  static const _vibrationKey = 'vibration';
  static const _boostsKey = 'boosts';

  final SharedPreferences _preferences;

  bool _isTutorialDone;
  Club? _club;
  String? _language;
  bool _hasVibration;
  List<String> _boosts;
  late List<MatchRecord> _matches;

  bool get isTutorialDone => _isTutorialDone;
  Club? get club => _club;

  /// Language code of the app; null follows the phone.
  String? get language => _language;
  bool get hasVibration => _hasVibration;

  /// Newest first.
  List<MatchRecord> get matches => List.unmodifiable(_matches);

  /// Whether the player has unlocked [boost].
  bool isUnlocked(KeeperBoost boost) =>
      boost.isUnlocked(matches: _matches.length, wins: count(Outcome.win));

  /// The three distinct unlocked boosts taken into a match, in saved order.
  List<String> get boostIds {
    final chosen = <String>[];
    for (final id in _boosts) {
      if (chosen.length == KeeperBoost.equippedCount) break;
      if (chosen.contains(id)) continue;
      final boost = _boostById(id);
      if (boost != null && isUnlocked(boost)) chosen.add(id);
    }
    for (final boost in keeperBoosts) {
      if (chosen.length == KeeperBoost.equippedCount) break;
      if (!chosen.contains(boost.id) && isUnlocked(boost)) {
        chosen.add(boost.id);
      }
    }
    return chosen;
  }

  KeeperBoost? _boostById(String id) {
    for (final boost in keeperBoosts) {
      if (boost.id == id) return boost;
    }
    return null;
  }

  Future<void> saveBoosts(List<String> ids) {
    _boosts = List.of(ids);
    notifyListeners();
    return _preferences.setStringList(_boostsKey, _boosts);
  }

  int count(Outcome outcome) =>
      _matches.where((match) => match.outcome == outcome).length;

  Future<void> finishTutorial() {
    _isTutorialDone = true;
    notifyListeners();
    return _preferences.setBool(_tutorialKey, true);
  }

  Future<void> saveLanguage(String language) {
    _language = language;
    notifyListeners();
    return _preferences.setString(_languageKey, language);
  }

  Future<void> saveVibration({required bool isOn}) {
    _hasVibration = isOn;
    notifyListeners();
    return _preferences.setBool(_vibrationKey, isOn);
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
