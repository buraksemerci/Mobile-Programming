import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

/// The game's own sounds, one file each in `assets/sounds`.
enum Sound {
  opening,
  tap,
  card,
  coin,
  sold,
  whistle,
  fulltime,
  kick,
  goal,
  miss,
  save,
  win,
  lose,
  pack,
  notice,
}

/// Plays the sounds, the music of the menu and the crowd of a match. Silent
/// until [start], so tests need no player; the phone's silent switch counts.
abstract final class Sounds {
  static const _musicVolume = .34, _tableVolume = .16, _crowdVolume = .3;

  static bool isOn = true;
  static bool _hasMusic = true, _isMenuOpen = false, _isAway = false;
  static int _matches = 0, _crowds = 0;

  static final _players = <Sound, AudioPlayer>{};
  static AudioPlayer? _music, _crowd;
  static AppLifecycleListener? _lifecycle;

  static set hasMusic(bool hasMusic) {
    if (_hasMusic == hasMusic) return;
    _hasMusic = hasMusic;
    _update();
  }

  static Future<void> start() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
      Future<AudioPlayer> load(String name, ReleaseMode mode) async {
        final player = AudioPlayer();
        await player.setReleaseMode(mode);
        await player.setSource(AssetSource('sounds/$name.wav'));
        return player;
      }

      await Future.wait([
        for (final sound in Sound.values)
          load(sound.name, ReleaseMode.stop).then((p) => _players[sound] = p),
      ]);
      _music = await load('menu', ReleaseMode.loop);
      _crowd = await load('crowd', ReleaseMode.loop);
    } on Object {
      return; // The game goes on without sound.
    }
    _lifecycle ??= AppLifecycleListener(
      onHide: () => _setAway(true),
      onShow: () => _setAway(false),
    );
    _update();
  }

  static void _setAway(bool isAway) {
    _isAway = isAway;
    _update();
  }

  static void play(Sound sound, {double volume = 1}) {
    final player = _players[sound];
    if (!isOn || _isAway || player == null) return;
    _quietly(() async {
      await player.stop();
      await player.setVolume(volume);
      await player.resume();
    });
  }

  /// The menu is there: its music begins.
  static void openMenu() {
    if (_isMenuOpen) return;
    _isMenuOpen = true;
    _update();
  }

  /// In a match the music steps back.
  static void enterMatch() => _count(match: 1);
  static void leaveMatch() => _count(match: -1);

  /// While the ball is in play the crowd is heard instead.
  static void enterStadium() => _count(crowd: 1);
  static void leaveStadium() => _count(crowd: -1);

  static void _count({int match = 0, int crowd = 0}) {
    _matches += match;
    _crowds += crowd;
    _update();
  }

  static void _update() {
    final isCrowd = isOn && !_isAway && _crowds > 0;
    final isMusic = _hasMusic && !_isAway && _isMenuOpen && _crowds == 0;
    _loop(_crowd, isOn: isCrowd, volume: _crowdVolume);
    _loop(
      _music,
      isOn: isMusic,
      volume: _matches > 0 ? _tableVolume : _musicVolume,
    );
  }

  static void _loop(
    AudioPlayer? player, {
    required bool isOn,
    required double volume,
  }) {
    if (player == null) return;
    _quietly(() async {
      if (!isOn) return player.pause();
      await player.setVolume(volume);
      if (player.state != PlayerState.playing) await player.resume();
    });
  }

  static void _quietly(Future<void> Function() action) =>
      unawaited(action().catchError((Object _) {}));
}
