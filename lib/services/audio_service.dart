import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum Sfx {
  jump,
  doubleJump,
  land,
  step,
  coin,
  gem,
  checkpoint,
  fail,
  bounce,
  boost,
  click,
  purchase,
  claim,
  crumble,
  laser,
  countdown,
  go,
  victory,
  medal,
}

String _file(Sfx s) => switch (s) {
      Sfx.jump => 'jump',
      Sfx.doubleJump => 'double_jump',
      Sfx.land => 'land',
      Sfx.step => 'step',
      Sfx.coin => 'coin',
      Sfx.gem => 'gem',
      Sfx.checkpoint => 'checkpoint',
      Sfx.fail => 'fail',
      Sfx.bounce => 'bounce',
      Sfx.boost => 'boost',
      Sfx.click => 'click',
      Sfx.purchase => 'purchase',
      Sfx.claim => 'claim',
      Sfx.crumble => 'crumble',
      Sfx.laser => 'laser',
      Sfx.countdown => 'countdown',
      Sfx.go => 'go',
      Sfx.victory => 'victory',
      Sfx.medal => 'medal',
    };

/// Music + sound effects + haptics. Every call is fire-and-forget and
/// failure-tolerant: audio problems must never break gameplay.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  double musicVolume = 0.6;
  double sfxVolume = 0.9;
  bool vibration = true;

  AudioPlayer? _music;
  String? _currentTrack;
  final List<AudioPlayer> _sfx = [];
  int _next = 0;
  bool _ready = false;
  bool _suspended = false;
  final Map<Sfx, DateTime> _last = {};

  Future<void> init() async {
    if (_ready) return;
    try {
      // Mix with other audio and never steal focus from our own players.
      await AudioPlayer.global.setAudioContext(AudioContext(
        android: AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ));
    } catch (e) {
      debugPrint('audio context: $e');
    }
    try {
      _music = AudioPlayer(playerId: 'music');
      await _music!.setReleaseMode(ReleaseMode.loop);
      for (var i = 0; i < 6; i++) {
        final p = AudioPlayer(playerId: 'sfx$i');
        await p.setReleaseMode(ReleaseMode.stop);
        _sfx.add(p);
      }
      _ready = true;
    } catch (e) {
      debugPrint('audio init failed: $e');
    }
  }

  void apply({required double music, required double sfx, required bool vibrate}) {
    musicVolume = music;
    sfxVolume = sfx;
    vibration = vibrate;
    _q(_music?.setVolume(musicVolume));
    if (musicVolume <= 0.001) {
      _q(_music?.pause());
    } else if (_currentTrack != null && !_suspended) {
      _q(_music?.resume());
    }
  }

  Future<void> playMusic(String track) async {
    if (!_ready || _music == null) return;
    if (_currentTrack == track) return;
    _currentTrack = track;
    if (musicVolume <= 0.001 || _suspended) return;
    try {
      await _music!.stop();
      await _music!.play(AssetSource('audio/$track.mp3'), volume: musicVolume);
    } catch (e) {
      debugPrint('music: $e');
    }
  }

  void play(Sfx s, {double volume = 1}) {
    if (!_ready || sfxVolume <= 0.001 || _suspended) return;
    // Rate-limit identical sounds (e.g. many coins in one frame).
    final now = DateTime.now();
    final last = _last[s];
    if (last != null && now.difference(last).inMilliseconds < 45) return;
    _last[s] = now;
    final p = _sfx[_next];
    _next = (_next + 1) % _sfx.length;
    _q(p.play(AssetSource('audio/${_file(s)}.wav'), volume: (sfxVolume * volume).clamp(0.0, 1.0).toDouble(), mode: PlayerMode.lowLatency));
  }

  void haptic(HapticStrength s) {
    if (!vibration) return;
    switch (s) {
      case HapticStrength.light:
        HapticFeedback.lightImpact();
      case HapticStrength.medium:
        HapticFeedback.mediumImpact();
      case HapticStrength.heavy:
        HapticFeedback.heavyImpact();
      case HapticStrength.select:
        HapticFeedback.selectionClick();
    }
  }

  /// App went to background: silence everything.
  void suspend() {
    _suspended = true;
    _q(_music?.pause());
  }

  void resume() {
    _suspended = false;
    if (_currentTrack != null && musicVolume > 0.001) {
      _q(_music?.resume());
    }
  }
}

enum HapticStrength { light, medium, heavy, select }

/// Swallows (and logs) errors from fire-and-forget audio calls.
void _q(Future<void>? f) {
  f?.catchError((Object e) {
    debugPrint('audio: $e');
  });
}
