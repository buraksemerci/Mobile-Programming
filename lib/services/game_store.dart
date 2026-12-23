import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/club.dart';
import '../core/models/keeper.dart';
import '../core/models/keeper_boost.dart';
import '../core/models/match_record.dart';
import '../core/models/pack.dart';

/// Everything this phone remembers: the club, the tutorial and past matches.
/// There is no account; the club is the player's identity.
class GameStore extends ChangeNotifier {
  GameStore(this._preferences)
    : _isTutorialDone = _preferences.getBool(_tutorialKey) ?? false,
      _language = _preferences.getString(_languageKey),
      _leagueCode = _preferences.getString(_leagueKey),
      _hasVibration = _preferences.getBool(_vibrationKey) ?? true,
      _boosts = _preferences.getStringList(_boostsKey) ?? const [] {
    if (_preferences.getString(_clubKey) case final source?) {
      _club = Club.fromJson(jsonDecode(source) as Map<String, dynamic>);
    }
    if (_preferences.getString(_keeperKey) case final source?) {
      _keeper = KeeperLook.fromJson(jsonDecode(source) as Map<String, dynamic>);
    }
    _packs = [
      for (final source in _preferences.getStringList(_packsKey) ?? const [])
        Pack.fromJson(jsonDecode(source) as Map<String, dynamic>),
    ];
    if (_preferences.getString(_cardsKey) case final source?) {
      final json = jsonDecode(source) as Map<String, dynamic>;
      _levels = Map<String, int>.from(json['levels'] as Map);
      _cards = Map<String, int>.from(json['cards'] as Map);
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
  static const _soundKey = 'sound', _musicKey = 'music';
  static const _boostsKey = 'boosts';
  static const _keeperKey = 'keeper';
  static const _packsKey = 'packs';
  static const _cardsKey = 'boostCards';
  static const _leagueKey = 'league', _leagueSeenKey = 'leagueSeen';

  final SharedPreferences _preferences;

  bool _isTutorialDone;
  Club? _club;
  String? _language;
  String? _leagueCode;
  bool _hasVibration;
  List<String> _boosts;
  late List<MatchRecord> _matches;
  KeeperLook? _keeper;
  late List<Pack> _packs;

  /// Levels of the boosts that came out of packs, and the cards left of each.
  Map<String, int> _levels = {}, _cards = {};

  bool get isTutorialDone => _isTutorialDone;
  Club? get club => _club;

  /// Language code of the app; null follows the phone.
  String? get language => _language;
  bool get hasVibration => _hasVibration;
  bool get hasSound => _preferences.getBool(_soundKey) ?? true;
  bool get hasMusic => _preferences.getBool(_musicKey) ?? true;

  /// The code of the league the club plays in.
  String? get leagueCode => _leagueCode;

  /// Up to when the player has read the chat of the league.
  int get leagueSeenAt => _preferences.getInt(_leagueSeenKey) ?? 0;

  Future<void> saveLeagueSeen(int at) =>
      _preferences.setInt(_leagueSeenKey, at);

  /// Newest first.
  List<MatchRecord> get matches => List.unmodifiable(_matches);

  /// Whether the player has unlocked [boost].
  bool isUnlocked(KeeperBoost boost) =>
      _levels.containsKey(boost.id) ||
      boost.isUnlocked(matches: _matches.length, wins: count(Outcome.win));

  /// The keeper the player has made; null before the story.
  KeeperLook? get keeper => _keeper;

  /// The packs that wait to be opened, oldest first.
  List<Pack> get packs => List.unmodifiable(_packs);

  int level(KeeperBoost boost) => _levels[boost.id] ?? 1;
  int cards(KeeperBoost boost) => _cards[boost.id] ?? 0;

  /// Cards the next level takes; null at the highest.
  int? cardsNeeded(KeeperBoost boost) => level(boost) < KeeperBoost.maxLevel
      ? KeeperBoost.levelCards[level(boost) - 1]
      : null;

  bool canUpgrade(KeeperBoost boost) => switch (cardsNeeded(boost)) {
    null => false,
    final needed => isUnlocked(boost) && cards(boost) >= needed,
  };

  /// Levels above the first of the boosts taken into a match.
  Map<String, int> get boostLevels => {
    for (final id in boostIds)
      if ((_levels[id] ?? 1) > 1) id: _levels[id]!,
  };

  /// A new start: the club and the keeper of the story, for good. What was
  /// played before belongs to another club.
  Future<void> found(KeeperLook keeper, Club club) async {
    _isTutorialDone = false;
    _matches = [];
    _boosts = [];
    _packs = [];
    _levels = {};
    _cards = {};
    _leagueCode = null;
    await Future.wait([
      for (final key in [_tutorialKey, _matchesKey, _boostsKey, _packsKey])
        _preferences.remove(key),
      _preferences.remove(_cardsKey),
      _preferences.remove(_leagueKey),
      saveClub(club),
      saveKeeper(keeper),
    ]);
  }

  /// Starts the wait of [pack]; one pack waits at a time.
  bool startPack(Pack pack, DateTime now) {
    final i = _packs.indexOf(pack);
    if (i < 0 || pack.opensAt != null) return false;
    if (_packs.any((other) => other.isWaiting(now))) return false;
    _packs = [..._packs]..[i] = pack.startedAt(now);
    notifyListeners();
    _savePacks();
    return true;
  }

  Future<void> saveKeeper(KeeperLook keeper) {
    _keeper = keeper;
    notifyListeners();
    return _preferences.setString(_keeperKey, jsonEncode(keeper));
  }

  /// Puts [pack] in the next free place; false when all are taken.
  bool addPack(Pack pack) {
    if (_packs.length >= Pack.slots) return false;
    _packs = [..._packs, pack];
    notifyListeners();
    _savePacks();
    return true;
  }

  /// Takes the cards out of a pack. The first card of a boost unlocks it.
  void openPack(Pack pack) {
    if (!_packs.contains(pack)) return;
    _packs = [..._packs]..remove(pack);
    final id = pack.boostId;
    final isNew = !isUnlocked(KeeperBoost.byId(id));
    _levels.putIfAbsent(id, () => 1);
    _cards[id] = (_cards[id] ?? 0) + pack.count - (isNew ? 1 : 0);
    notifyListeners();
    _savePacks();
    _saveCards();
  }

  void upgrade(KeeperBoost boost) {
    if (!canUpgrade(boost)) return;
    _cards[boost.id] = cards(boost) - cardsNeeded(boost)!;
    _levels[boost.id] = level(boost) + 1;
    notifyListeners();
    _saveCards();
  }

  Future<void> _savePacks() => _preferences.setStringList(_packsKey, [
    for (final pack in _packs) jsonEncode(pack),
  ]);

  Future<void> _saveCards() => _preferences.setString(
    _cardsKey,
    jsonEncode({'levels': _levels, 'cards': _cards}),
  );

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

  Future<void> saveLeague(String? code) async {
    _leagueCode = code;
    notifyListeners();
    code == null
        ? await _preferences.remove(_leagueKey)
        : await _preferences.setString(_leagueKey, code);
  }

  Future<void> saveVibration({required bool isOn}) {
    _hasVibration = isOn;
    notifyListeners();
    return _preferences.setBool(_vibrationKey, isOn);
  }

  Future<void> saveSound({required bool isOn}) async {
    await _preferences.setBool(_soundKey, isOn);
    notifyListeners();
  }

  Future<void> saveMusic({required bool isOn}) async {
    await _preferences.setBool(_musicKey, isOn);
    notifyListeners();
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
