import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../providers/progress_provider.dart';

enum MusicTrack { menu, game }

/// Plays background music + sound effects and haptics, honouring the
/// ON/OFF switches stored in [ProgressProvider].
class SoundManager with WidgetsBindingObserver {
  SoundManager(this.settings) {
    WidgetsBinding.instance.addObserver(this);
    settings.addListener(_onSettings);
  }

  final ProgressProvider settings;
  final AudioPlayer _music = AudioPlayer();
  final Map<String, AudioPlayer> _fx = {};
  MusicTrack? _track;
  bool _musicActive = false;
  bool _inForeground = true;

  static const Map<String, String> _files = {
    'click': 'sounds/click.wav',
    'select': 'sounds/select.wav',
    'deselect': 'sounds/deselect.wav',
    'invalid': 'sounds/invalid.wav',
    'pour': 'sounds/pour.wav',
    'tube_complete': 'sounds/tube_complete.wav',
    'win': 'sounds/win.wav',
  };

  static const Map<MusicTrack, String> _tracks = {
    MusicTrack.menu: 'sounds/menu_music.wav',
    MusicTrack.game: 'sounds/game_music.wav',
  };

  Future<void> init() async {
    try {
      // Let music and effects play together on Android.
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
      );
    } catch (_) {}
    try {
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.setVolume(0.38);
      for (final key in _files.keys) {
        final p = AudioPlayer();
        await p.setReleaseMode(ReleaseMode.stop);
        _fx[key] = p;
      }
    } catch (_) {}
  }

  // ---------------- music ----------------
  Future<void> playMusic(MusicTrack track) async {
    final changed = _track != track;
    _track = track;
    if (!settings.musicOn || !_inForeground) return;
    if (!changed && _musicActive) return;
    try {
      await _music.stop();
      await _music.play(AssetSource(_tracks[track]!), volume: 0.38);
      _musicActive = true;
    } catch (_) {
      _musicActive = false;
    }
  }

  Future<void> _stopMusic() async {
    try {
      await _music.pause();
    } catch (_) {}
    _musicActive = false;
  }

  void _onSettings() {
    if (settings.musicOn) {
      if (!_musicActive && _track != null) playMusic(_track!);
    } else {
      _stopMusic();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _inForeground = true;
      if (settings.musicOn && _track != null) {
        _music.resume().catchError((_) {});
        _musicActive = true;
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _inForeground = false;
      _stopMusic();
    }
  }

  // ---------------- sound effects ----------------
  Future<void> _play(String key, {double volume = 1.0}) async {
    if (!settings.sfxOn) return;
    try {
      final p = _fx[key];
      if (p == null) return;
      await p.stop();
      await p.play(AssetSource(_files[key]!), volume: volume);
    } catch (_) {}
  }

  void click() {
    _play('click', volume: 0.8);
    haptic(HapticKind.selection);
  }

  void select() {
    _play('select');
    haptic(HapticKind.light);
  }

  void deselect() {
    _play('deselect', volume: 0.8);
    haptic(HapticKind.selection);
  }

  void invalid() {
    _play('invalid');
    haptic(HapticKind.heavy);
  }

  void pour() {
    _play('pour', volume: 0.9);
    haptic(HapticKind.light);
  }

  Future<void> stopPour() async {
    try {
      final p = _fx['pour'];
      if (p == null) return;
      await p.setVolume(0.35);
      await Future.delayed(const Duration(milliseconds: 40));
      await p.stop();
      await p.setVolume(1.0);
    } catch (_) {}
  }

  void tubeComplete() {
    _play('tube_complete');
    haptic(HapticKind.medium);
  }

  void win() {
    _play('win');
    haptic(HapticKind.heavy);
  }

  // ---------------- haptics ----------------
  void haptic(HapticKind kind) {
    if (!settings.vibrationOn) return;
    switch (kind) {
      case HapticKind.selection:
        HapticFeedback.selectionClick();
        break;
      case HapticKind.light:
        HapticFeedback.lightImpact();
        break;
      case HapticKind.medium:
        HapticFeedback.mediumImpact();
        break;
      case HapticKind.heavy:
        HapticFeedback.heavyImpact();
        break;
    }
  }
}

enum HapticKind { selection, light, medium, heavy }
