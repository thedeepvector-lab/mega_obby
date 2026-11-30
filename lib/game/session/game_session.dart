import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/catalog.dart';
import '../../data/economy.dart';
import '../../services/audio_service.dart';
import '../../state/app_state.dart';
import '../engine/avatar_model.dart';
import '../engine/level_data.dart';
import '../engine/physics_config.dart';
import '../engine/world.dart';
import '../engine/world_theme.dart';
import '../math/vec.dart';
import '../render/camera.dart';
import '../render/particles.dart';

/// Explicit gameplay states (PRD §11).
enum SessionState { loading, ready, playing, paused, respawning, completed, error }

/// Short message shown in the centre of the HUD.
class HudToast {
  final String text;
  final int color;
  final double at;
  HudToast(this.text, this.color, this.at);
}

/// Owns one attempt at a level: the world simulation, camera, input mapping,
/// effects, timer and the state machine. The game screen drives [tick] from a
/// Ticker and renders whatever this exposes.
class GameSession extends ChangeNotifier {
  final LevelMeta meta;
  final AppState app;
  final AudioService audio;

  SessionState state = SessionState.loading;
  SessionState _beforePause = SessionState.playing;
  String? error;

  LevelData? data;
  GameWorld? world;
  WorldTheme theme;
  final Camera3D cam = Camera3D();
  final ParticleSystem particles = ParticleSystem();
  final PlayerInput _input = PlayerInput();

  /// Repaint signal for the 3D view (bumped every frame).
  final ValueNotifier<int> frame = ValueNotifier(0);

  // Run data
  String runId = '';
  double runTime = 0;
  int deaths = 0;
  int jumps = 0;
  int _checkpointsThisRun = 0;
  double stateTime = 0;
  double countdown = 3;
  double renderTime = 0;
  double _acc = 0;
  RunResult? result;
  RewardSummary? rewards;
  bool _finishHandled = false;
  bool _disposed = false;
  bool _statsRecorded = false;
  int _lastCountdownBeep = 4;

  // HUD
  HudToast? toast;
  String? hint;
  double hintUntil = 0;
  DeathCause? lastDeath;

  // Controls (set by the HUD widgets)
  double joyX = 0, joyY = 0;
  bool _jumpQueued = false;
  bool jumpHeld = false;
  double _dragX = 0, _dragY = 0;
  double _lastDrag = -10;
  bool _recenter = false;

  // Camera feel
  double _shake = 0;
  double _trailClock = 0;
  final List<int> _trailColors;

  GameSession({required this.meta, required this.app, AudioService? audio})
      : audio = audio ?? AudioService.instance,
        theme = WorldTheme.byId(meta.theme),
        _trailColors = Catalog.byId[app.look.trail]?.colors ?? const [] {
    particles.capacity = app.settings.highGraphics ? 260 : 90;
  }

  Player? get player => world?.player;
  bool get inputEnabled => state == SessionState.playing;
  int get coins => world?.coinsCollected ?? 0;
  bool get gem => world?.gemCollected ?? false;

  Future<void> load() async {
    state = SessionState.loading;
    error = null;
    notifyListeners();
    try {
      final d = data ?? await app.repo.load(meta);
      if (_disposed) return;
      data = d;
      _startRun();
      audio.playMusic(theme.music);
    } catch (e) {
      if (_disposed) return;
      error = '$e';
      state = SessionState.error;
      notifyListeners();
    }
  }

  void _startRun() {
    final d = data!;
    world = GameWorld(d);
    runId = '${meta.id}-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 30)}';
    runTime = 0;
    deaths = 0;
    jumps = 0;
    _checkpointsThisRun = 0;
    result = null;
    rewards = null;
    _finishHandled = false;
    _statsRecorded = false;
    toast = null;
    hint = null;
    particles.clear();
    countdown = 3.0;
    _lastCountdownBeep = 4;
    state = SessionState.ready;
    stateTime = 0;
    joyX = 0;
    joyY = 0;
    _jumpQueued = false;
    cam.yaw = d.spawnYaw;
    cam.pitch = 0.42;
    cam.distance = 7.5;
    final p = world!.player.pos;
    cam.target.set(p.x, p.y + 1.3, p.z);
    notifyListeners();
  }

  /// Restart the level from scratch (temporary run data only).
  void restart() {
    if (data == null) return;
    _recordStats();
    _startRun();
  }

  void pause() {
    if (state == SessionState.playing || state == SessionState.ready || state == SessionState.respawning) {
      _beforePause = state;
      state = SessionState.paused;
      joyX = 0;
      joyY = 0;
      jumpHeld = false;
      notifyListeners();
    }
  }

  void resume() {
    if (state != SessionState.paused) return;
    state = _beforePause;
    _acc = 0;
    notifyListeners();
  }

  /// Called when leaving the level without finishing.
  void abandon() => _recordStats();

  void _recordStats() {
    if (_statsRecorded || world == null) return;
    _statsRecorded = true;
    if (jumps == 0 && runTime < 1) return;
    app.recordPlayStats(jumps: jumps, falls: deaths, seconds: runTime, checkpoints: _checkpointsThisRun);
  }

  // ------------------------------------------------------------- controls
  void pressJump() {
    jumpHeld = true;
    if (inputEnabled) _jumpQueued = true;
  }

  void releaseJump() => jumpHeld = false;

  void dragCamera(double dx, double dy) {
    if (state == SessionState.paused) return;
    _dragX += dx;
    _dragY += dy;
    _lastDrag = renderTime;
  }

  void recenterCamera() => _recenter = true;

  // ------------------------------------------------------------- loop
  void tick(double dt) {
    if (dt > 0.05) dt = 0.05;
    final w = world;
    if (w == null || state == SessionState.loading || state == SessionState.error) return;
    if (state == SessionState.paused) {
      frame.value++;
      return;
    }
    renderTime += dt;
    stateTime += dt;
    switch (state) {
      case SessionState.ready:
        countdown -= dt;
        final beep = countdown.ceil();
        if (beep < _lastCountdownBeep && beep >= 1) {
          _lastCountdownBeep = beep;
          audio.play(Sfx.countdown);
        }
        if (countdown <= 0) {
          state = SessionState.playing;
          stateTime = 0;
          audio.play(Sfx.go);
          notifyListeners();
        }
      case SessionState.playing:
        runTime += dt;
        _simulate(w, dt);
      case SessionState.respawning:
        runTime += dt;
        _simulate(w, dt);
        if (stateTime > 0.95) {
          w.respawn();
          particles.ring(w.player.pos.x, w.player.pos.y + 0.2, w.player.pos.z, 0xFFFFFFFF, count: 18, speed: 4);
          cam.yaw = cam.yaw + angleDelta(cam.yaw, w.respawnYaw);
          final p = w.player.pos;
          cam.target.set(p.x, p.y + 1.3, p.z);
          state = SessionState.playing;
          stateTime = 0;
          notifyListeners();
        }
      case SessionState.completed:
        _simulate(w, dt);
      default:
        break;
    }
    _updateCamera(w, dt);
    particles.update(dt);
    if (toast != null && renderTime - toast!.at > 1.8) {
      toast = null;
      notifyListeners();
    }
    if (hint != null && renderTime > hintUntil) {
      hint = null;
      notifyListeners();
    }
    frame.value++;
  }

  void _simulate(GameWorld w, double dt) {
    final playing = state == SessionState.playing;
    // Joystick (screen) → world, relative to the camera heading.
    final fx = cam.forwardX, fz = cam.forwardZ, rx = cam.rightX, rz = cam.rightZ;
    final up = -joyY;
    _input.moveX = playing ? fx * up + rx * joyX : 0;
    _input.moveZ = playing ? fz * up + rz * joyX : 0;
    _input.jumpHeld = playing && jumpHeld;
    _acc += dt;
    var steps = 0;
    while (_acc >= PhysicsConfig.dt && steps < 8) {
      _input.jumpPressed = playing && _jumpQueued;
      _jumpQueued = false;
      w.step(_input);
      _acc -= PhysicsConfig.dt;
      steps++;
      if (w.events.isNotEmpty) _handleEvents(w);
    }
    if (steps >= 8) _acc = 0;
    _trail(w, dt);
  }

  void _toast(String text, int color) => toast = HudToast(text, color, renderTime);

  void _handleEvents(GameWorld w) {
    final p = w.player;
    for (final e in w.events) {
      switch (e.type) {
        case WorldEventType.jump:
          jumps++;
          audio.play(Sfx.jump, volume: 0.8);
          particles.burst(p.pos.x, p.pos.y + 0.05, p.pos.z, 0xCCFFFFFF, count: app.settings.highGraphics ? 6 : 3, speed: 2, up: 0.8, life: 0.35, gravity: 0);
          _trailBurst(p.pos, 6);
        case WorldEventType.doubleJump:
          jumps++;
          audio.play(Sfx.doubleJump);
          particles.ring(p.pos.x, p.pos.y + 0.1, p.pos.z, 0xFF22F0FF, count: 14, speed: 4);
          _trailBurst(p.pos, 8);
        case WorldEventType.land:
          audio.play(Sfx.land, volume: math.min(1.0, 0.3 + e.value));
          if (e.value > 0.55) {
            audio.haptic(HapticStrength.light);
            if (!app.settings.reduceMotion) _shake = math.max(_shake, math.min(0.25, e.value * 0.12));
          }
          particles.burst(p.pos.x, p.pos.y + 0.05, p.pos.z, 0xB3E8E2D8,
              count: app.settings.highGraphics ? 8 : 4, speed: 2.4, up: 0.6, life: 0.4, size: 0.14, gravity: 0);
        case WorldEventType.step:
          audio.play(Sfx.step, volume: 0.35);
        case WorldEventType.coin:
          audio.play(Sfx.coin, volume: 0.8);
          particles.burst(e.pos.x, e.pos.y, e.pos.z, 0xFFFFD23F, count: 8, speed: 2.5, up: 2.5, life: 0.45, size: 0.09);
          notifyListeners();
        case WorldEventType.gem:
          audio.play(Sfx.gem);
          audio.haptic(HapticStrength.medium);
          particles.burst(e.pos.x, e.pos.y, e.pos.z, 0xFFB07CFF, count: 20, speed: 4, up: 4, life: 0.8, size: 0.12);
          _toast('Hidden gem found!', 0xFFB07CFF);
          notifyListeners();
        case WorldEventType.checkpoint:
          audio.play(Sfx.checkpoint);
          audio.haptic(HapticStrength.medium);
          _checkpointsThisRun++;
          particles.ring(e.pos.x, e.pos.y + 0.3, e.pos.z, 0xFF2ECC71, count: 24, speed: 6, life: 0.6, size: 0.14);
          particles.burst(e.pos.x, e.pos.y + 1.5, e.pos.z, 0xFFFFFFFF, count: 14, speed: 3, up: 5, life: 0.8);
          final cp = w.activeCheckpoint;
          _toast(cp?.timer != null ? 'Final stage! Beat the clock!' : 'Checkpoint ${e.value.toInt()} saved!', 0xFF2ECC71);
          notifyListeners();
        case WorldEventType.bounce:
          audio.play(Sfx.bounce);
          audio.haptic(HapticStrength.light);
          particles.ring(p.pos.x, p.pos.y + 0.1, p.pos.z, 0xFF3CF06E, count: 16, speed: 5);
        case WorldEventType.boost:
          audio.play(Sfx.boost);
          audio.haptic(HapticStrength.light);
          particles.burst(p.pos.x, p.pos.y + 0.3, p.pos.z, 0xFFFFB020, count: 14, speed: 3, up: 1.5, life: 0.5);
        case WorldEventType.knock:
          audio.play(Sfx.land);
          audio.haptic(HapticStrength.medium);
          if (!app.settings.reduceMotion) _shake = math.max(_shake, 0.25);
          particles.burst(p.pos.x, p.pos.y + 1, p.pos.z, 0xFFFFFFFF, count: 8, speed: 3, up: 2, life: 0.3);
        case WorldEventType.crumble:
          audio.play(Sfx.crumble, volume: 0.7);
        case WorldEventType.death:
          deaths++;
          lastDeath = e.cause;
          audio.play(Sfx.fail);
          audio.haptic(HapticStrength.heavy);
          if (!app.settings.reduceMotion) _shake = 0.35;
          final col = e.cause == DeathCause.lava ? 0xFFFF5A1F : (e.cause == DeathCause.laser ? 0xFFFF2B4A : 0xFFFFFFFF);
          particles.burst(p.pos.x, p.pos.y + 0.9, p.pos.z, col, count: app.settings.highGraphics ? 26 : 12, speed: 5, up: 5, life: 0.8, size: 0.16);
          _toast(_deathText(e.cause), 0xFFFF4757);
          state = SessionState.respawning;
          stateTime = 0;
          notifyListeners();
        case WorldEventType.finish:
          _onFinish(w);
        case WorldEventType.hint:
          if (app.settings.showHints && e.text != null) {
            hint = e.text;
            hintUntil = renderTime + 6;
            notifyListeners();
          }
      }
    }
    w.events.clear();
  }

  String _deathText(DeathCause? c) => switch (c) {
        DeathCause.lava => 'Too hot! Back to the checkpoint',
        DeathCause.laser => 'Zapped by a laser!',
        DeathCause.spinner => 'Shocked! Watch the spinners',
        DeathCause.crushed => 'Squashed! Wait for the block',
        DeathCause.timer => 'Out of time! Try again',
        _ => 'Whoops! Respawning…',
      };

  void _onFinish(GameWorld w) {
    if (_finishHandled) return;
    _finishHandled = true;
    state = SessionState.completed;
    stateTime = 0;
    audio.play(Sfx.victory);
    audio.haptic(HapticStrength.heavy);
    final p = w.player.pos;
    const confetti = [0xFFFF4757, 0xFFFFD23F, 0xFF2ECC71, 0xFF4FA3FF, 0xFFB07CFF, 0xFFFF7AB6];
    for (final c in confetti) {
      particles.burst(p.x, p.y + 2.5, p.z, c, count: app.settings.highGraphics ? 10 : 5, speed: 5, up: 8, life: 1.6, size: 0.12, gravity: 8);
    }
    final r = RunResult(
      runId: runId,
      meta: meta,
      time: runTime,
      deaths: deaths,
      coins: w.coinsCollected,
      gem: w.gemCollected,
      checkpoints: w.checkpointsActivated,
      jumps: jumps,
    );
    result = r;
    _recordStats();
    rewards = app.processRun(r);
    notifyListeners();
  }

  void _trailBurst(Vec3 p, int n) {
    if (_trailColors.isEmpty) return;
    for (var i = 0; i < n; i++) {
      final c = _trailColors[i % _trailColors.length];
      particles.burst(p.x, p.y + 0.1, p.z, c, count: 1, speed: 2.5, up: 1.5, life: 0.6, size: 0.1, gravity: 2);
    }
  }

  void _trail(GameWorld w, double dt) {
    if (_trailColors.isEmpty) return;
    final p = w.player;
    if (p.dead || p.speedXZ < 1.5) return;
    _trailClock += dt;
    final every = app.settings.highGraphics ? 0.035 : 0.09;
    while (_trailClock > every) {
      _trailClock -= every;
      final c = _trailColors[(renderTime * 10).floor() % _trailColors.length];
      particles.add(Particle(p.pos.x + particles.rand(-0.2, 0.2), p.pos.y + particles.rand(0.1, 0.6), p.pos.z + particles.rand(-0.2, 0.2),
          particles.rand(-0.3, 0.3), particles.rand(0.2, 0.8), particles.rand(-0.3, 0.3), 0.55, 0.09, c));
    }
  }

  // ------------------------------------------------------------- camera
  void _updateCamera(GameWorld w, double dt) {
    final s = app.settings;
    final p = w.player;
    final sens = s.cameraSensitivity;
    if (_dragX != 0 || _dragY != 0) {
      cam.yaw += _dragX * 0.0065 * sens;
      cam.pitch = clampD(cam.pitch + _dragY * 0.0045 * sens, 0.08, 1.15);
      _dragX = 0;
      _dragY = 0;
    }
    if (_recenter) {
      final d = angleDelta(cam.yaw, p.facing);
      cam.yaw += d * math.min(1.0, dt * 10);
      cam.pitch += (0.42 - cam.pitch) * math.min(1.0, dt * 8);
      if (d.abs() < 0.02) _recenter = false;
    } else if (s.autoCamera && renderTime - _lastDrag > 1.2 && p.speedXZ > 2.5 && state == SessionState.playing) {
      final d = angleDelta(cam.yaw, p.facing);
      // Only follow when running roughly away from the camera.
      if (d.abs() < 2.0) cam.yaw += d * math.min(1.0, dt * 0.9);
    }
    final tx = p.pos.x, ty = p.pos.y + 1.3, tz = p.pos.z;
    final kh = 1 - math.exp(-dt * 12);
    final kv = 1 - math.exp(-dt * (p.grounded ? 9 : 4));
    cam.target.set(cam.target.x + (tx - cam.target.x) * kh, cam.target.y + (ty - cam.target.y) * kv, cam.target.z + (tz - cam.target.z) * kh);
    if (state == SessionState.respawning) {
      cam.target.y = math.max(cam.target.y, w.level.killY + 6);
    }
    // Pull in when geometry sits between the player and the camera.
    var dist = 7.5;
    final cp = math.cos(cam.pitch);
    final fx = math.sin(cam.yaw) * cp, fy = -math.sin(cam.pitch), fz = math.cos(cam.yaw) * cp;
    for (var d = 7.5; d >= 2.5; d -= 0.5) {
      final ex = cam.target.x - fx * d, ey = cam.target.y - fy * d, ez = cam.target.z - fz * d;
      var blocked = false;
      for (final so in w.solids) {
        if (so.box.dist2(ex, ey, ez) < 0.09) {
          blocked = true;
          break;
        }
      }
      dist = d;
      if (!blocked) break;
    }
    cam.distance += (dist - cam.distance) * math.min(1.0, dt * (dist < cam.distance ? 14 : 3));
    if (_shake > 0) {
      _shake = math.max(0, _shake - dt);
      final a = _shake * 0.6;
      cam.target.x += math.sin(renderTime * 61) * a;
      cam.target.y += math.cos(renderTime * 57) * a;
    }
  }

  /// Avatar parts for the current frame.
  List<AvatarPart> avatarParts() {
    final w = world;
    if (w == null) return const [];
    final p = w.player;
    if (p.dead && stateTime > 0.12 && state == SessionState.respawning) return const [];
    final anim = p.anim;
    final pose = switch (anim) {
      PlayerAnim.idle => AvatarPose.idle,
      PlayerAnim.run => AvatarPose.run,
      PlayerAnim.jump => AvatarPose.jump,
      PlayerAnim.fall => AvatarPose.fall,
      PlayerAnim.celebrate => AvatarPose.emote,
      PlayerAnim.fail => AvatarPose.fail,
    };
    // Celebrations face the camera.
    final facing = anim == PlayerAnim.celebrate ? cam.yaw + math.pi : p.facing;
    return buildAvatar(
      look: app.look,
      feet: p.pos,
      facing: facing,
      pose: pose,
      time: p.animClock,
      speed: p.speedXZ,
      squash: p.landSquash,
    );
  }

  /// Seconds left on a timed final stage, or null.
  double? get stageTimer => world?.countdown;

  /// Height of the rising lava below the player (boss level), or null.
  double? get lavaGap {
    final w = world;
    final ly = w?.lavaY;
    if (w == null || ly == null) return null;
    return w.player.pos.y - ly;
  }

  @override
  void dispose() {
    _disposed = true;
    frame.dispose();
    super.dispose();
  }
}
