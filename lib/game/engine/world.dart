import 'dart:math' as math;

import '../math/vec.dart';
import 'entities.dart';
import 'level_data.dart';
import 'physics_config.dart';

enum WorldEventType {
  jump,
  doubleJump,
  land,
  step,
  coin,
  gem,
  checkpoint,
  bounce,
  boost,
  knock,
  crumble,
  death,
  finish,
  hint,
}

enum DeathCause { fall, lava, laser, spinner, crushed, timer }

class WorldEvent {
  final WorldEventType type;
  final Vec3 pos;
  final DeathCause? cause;
  final String? text;
  final double value;
  WorldEvent(this.type, this.pos, {this.cause, this.text, this.value = 0});
}

/// Joystick + jump input for one frame, already rotated into world space.
class PlayerInput {
  double moveX = 0;
  double moveZ = 0;
  bool jumpPressed = false;
  bool jumpHeld = false;

  void clear() {
    moveX = 0;
    moveZ = 0;
    jumpPressed = false;
    jumpHeld = false;
  }
}

enum PlayerAnim { idle, run, jump, fall, celebrate, fail }

class Player {
  final Vec3 pos = Vec3.zero(); // feet centre
  final Vec3 vel = Vec3.zero();
  double facing = 0;
  bool grounded = false;
  Solid? ground;
  double coyote = 0;
  double buffer = 0;
  int jumpsUsed = 0;
  double boost = 0;
  double knock = 0;
  double airTime = 0;
  double stepDist = 0;
  double landSquash = 0;
  bool onIce = false;
  bool lowGravity = false;
  bool dead = false;
  bool finished = false;
  double animClock = 0;
  final Aabb box = Aabb(0, 0, 0, 0, 0, 0);

  void syncBox() {
    const h = PhysicsConfig.halfWidth;
    box.minX = pos.x - h;
    box.maxX = pos.x + h;
    box.minZ = pos.z - h;
    box.maxZ = pos.z + h;
    box.minY = pos.y;
    box.maxY = pos.y + PhysicsConfig.height;
  }

  double get speedXZ => math.sqrt(vel.x * vel.x + vel.z * vel.z);

  PlayerAnim get anim {
    if (finished) return PlayerAnim.celebrate;
    if (dead) return PlayerAnim.fail;
    if (!grounded) return vel.y > 0 ? PlayerAnim.jump : PlayerAnim.fall;
    return speedXZ > 0.6 ? PlayerAnim.run : PlayerAnim.idle;
  }
}

/// Deterministic simulation of one level: obstacles, the player controller,
/// collisions, hazards, pickups and triggers. Rendering and UI read from it;
/// it never touches Flutter widgets so it can be unit-tested headlessly.
class GameWorld {
  final LevelData level;
  final bool doubleJumpEnabled;

  final List<Solid> solids = [];
  final List<Solid> lava = [];
  final List<Spinner> spinners = [];
  final List<Pendulum> pendulums = [];
  final List<Laser> lasers = [];
  final List<Zone> zones = [];
  final List<Pickup> coins = [];
  final List<Pickup> gems = [];
  final List<Checkpoint> checkpoints = [];
  final List<Hint> hints = [];
  final List<Decor> decor = [];
  Finish? finish;

  final Player player = Player();
  final List<WorldEvent> events = [];

  /// Obstacle clock (keeps running across respawns so patterns stay fair).
  double time = 0;

  /// Time since the last (re)spawn — drives rising lava.
  double lifeTime = 0;

  Checkpoint? activeCheckpoint;
  double? countdown;
  double lavaBase = 0;
  double? lavaY;
  Hint? currentHint;
  final Set<Hint> _shownHints = {};

  GameWorld(this.level) : doubleJumpEnabled = level.meta.doubleJump {
    var id = 0;
    for (final e in level.entities) {
      switch (e['t']) {
        case 'box':
          final s = Solid.box(id++, e);
          if (s.kind == BoxKind.lava) {
            lava.add(s);
          } else {
            solids.add(s);
          }
        case 'mover':
          solids.add(Solid.mover(id++, e));
        case 'faller':
          solids.add(Solid.faller(id++, e));
        case 'spinner':
          spinners.add(Spinner(e));
        case 'pendulum':
          pendulums.add(Pendulum(e));
        case 'laser':
          lasers.add(Laser(e));
        case 'zone':
          zones.add(Zone(e));
        case 'coin':
          coins.add(Pickup(Vec3.fromList(e['p'] as List)));
        case 'gem':
          gems.add(Pickup(Vec3.fromList(e['p'] as List), gem: true));
        case 'cp':
          checkpoints.add(Checkpoint(e));
        case 'finish':
          finish = Finish(e);
        case 'hint':
          hints.add(Hint(e));
        case 'decor':
          decor.add(Decor(e));
      }
    }
    checkpoints.sort((a, b) => a.index.compareTo(b.index));
    if (level.risingLava != null) lavaBase = level.risingLava!.start;
    _placePlayer(level.spawn, level.spawnYaw);
    _updateObstacles(0);
  }

  int get coinsCollected => coins.where((c) => c.collected).length;
  bool get gemCollected => gems.any((g) => g.collected);
  int get checkpointsActivated => checkpoints.where((c) => c.active).length;

  Vec3 get respawnPoint => activeCheckpoint?.pos ?? level.spawn;
  double get respawnYaw => activeCheckpoint?.yaw ?? level.spawnYaw;

  /// Course outline spawn → checkpoints → finish, used for the progress bar.
  late final List<Vec3> _route = [
    level.spawn,
    for (final c in checkpoints) c.pos,
    if (finish != null) finish!.pos,
  ];
  late final List<double> _routeLen = () {
    final out = <double>[0];
    for (var i = 1; i < _route.length; i++) {
      out.add(out.last + _route[i - 1].distanceTo(_route[i]));
    }
    return out;
  }();
  double _bestProgress = 0;

  /// 0..1 progress along the course (never goes backwards within a life).
  double get progress {
    if (player.finished) return 1;
    final total = _routeLen.last;
    if (total < 1 || _route.length < 2) return 0;
    final seg = math.min(activeCheckpoint?.index ?? 0, _route.length - 2);
    final a = _route[seg], b = _route[seg + 1];
    final segLen = a.distanceTo(b);
    final frac = segLen < 0.1 ? 1.0 : clampD(1 - player.pos.distanceTo(b) / segLen, 0, 1);
    final p = (_routeLen[seg] + frac * segLen) / total;
    if (p > _bestProgress) _bestProgress = p;
    return _bestProgress;
  }

  /// Progress fraction of each checkpoint, for markers on the progress bar.
  List<double> get checkpointMarks {
    final total = _routeLen.last;
    if (total < 1) return const [];
    return [for (var i = 1; i <= checkpoints.length && i < _routeLen.length; i++) _routeLen[i] / total];
  }

  void _placePlayer(Vec3 p, double yaw) {
    final pl = player;
    pl.pos.set(p.x, p.y + 0.02, p.z);
    pl.vel.set(0, 0, 0);
    pl.facing = yaw;
    pl.grounded = false;
    pl.ground = null;
    pl.coyote = 0;
    pl.buffer = 0;
    pl.jumpsUsed = 0;
    pl.boost = 0;
    pl.knock = 0;
    pl.airTime = 0;
    pl.dead = false;
    pl.finished = false;
    pl.syncBox();
  }

  void _emit(WorldEventType t, {DeathCause? cause, String? text, double value = 0, Vec3? at}) {
    events.add(WorldEvent(t, at ?? player.pos.copy(), cause: cause, text: text, value: value));
  }

  /// Respawn at the active checkpoint, restoring temporary obstacle state.
  void respawn() {
    for (final s in solids) {
      s.reset();
    }
    lifeTime = 0;
    final cp = activeCheckpoint;
    if (level.risingLava != null) {
      lavaBase = cp?.lavaReset ?? level.risingLava!.start;
    }
    countdown = cp?.timer;
    _placePlayer(respawnPoint, respawnYaw);
  }

  void _updateObstacles(double dt) {
    for (final s in solids) {
      if (s.isDynamic) s.update(time, dt);
    }
    for (final s in spinners) {
      s.update(time);
    }
    for (final p in pendulums) {
      p.update(time);
    }
    for (final l in lasers) {
      l.update(time);
    }
    final rl = level.risingLava;
    if (rl != null) {
      lavaY = lavaBase + rl.speed * math.max(0.0, lifeTime - rl.delay);
    }
  }

  /// Advance one fixed physics step.
  void step(PlayerInput input) {
    const dt = PhysicsConfig.dt;
    time += dt;
    lifeTime += dt;
    _updateObstacles(dt);
    final p = player;
    p.animClock += dt;
    if (p.landSquash > 0) p.landSquash = math.max(0, p.landSquash - dt * 4);
    if (p.dead || p.finished) {
      if (p.finished) {
        p.vel.x *= 0.9;
        p.vel.z *= 0.9;
      }
      return;
    }

    // Ride moving platforms.
    final g = p.ground;
    if (p.grounded && g != null && g.isDynamic && g.active) {
      p.pos.x += g.delta.x;
      p.pos.y += g.delta.y;
      p.pos.z += g.delta.z;
    }

    // Zones and surface flags.
    p.syncBox();
    p.lowGravity = false;
    for (final z in zones) {
      if (z.box.containsPoint(p.pos.x, p.pos.y + 0.9, p.pos.z)) {
        p.lowGravity = true;
        break;
      }
    }
    p.onIce = p.grounded && g != null && g.kind == BoxKind.ice;

    // --- Horizontal control --------------------------------------------------
    var mx = input.moveX, mz = input.moveZ;
    final mag = math.sqrt(mx * mx + mz * mz);
    if (mag > 1) {
      mx /= mag;
      mz /= mag;
    }
    final hasInput = mag > 0.08;
    if (p.boost > 0) p.boost -= dt;
    if (p.knock > 0) p.knock -= dt;
    final maxSpeed = PhysicsConfig.runSpeed * (p.boost > 0 ? PhysicsConfig.boostMultiplier : 1.0);
    final tx = mx * maxSpeed, tz = mz * maxSpeed;
    double accel;
    if (p.knock > 0) {
      accel = 6;
    } else if (p.grounded) {
      if (p.onIce) {
        accel = hasInput ? PhysicsConfig.iceAccel : PhysicsConfig.iceDecel;
      } else {
        accel = hasInput ? PhysicsConfig.groundAccel : PhysicsConfig.groundDecel;
      }
    } else {
      accel = hasInput ? PhysicsConfig.airAccel : 5.0;
    }
    final dvx = tx - p.vel.x, dvz = tz - p.vel.z;
    final dv = math.sqrt(dvx * dvx + dvz * dvz);
    final maxDv = accel * dt;
    if (dv <= maxDv) {
      p.vel.x = tx;
      p.vel.z = tz;
    } else {
      p.vel.x += dvx / dv * maxDv;
      p.vel.z += dvz / dv * maxDv;
    }
    if (p.speedXZ > 0.4 && hasInput) {
      final target = math.atan2(p.vel.x, p.vel.z);
      p.facing += angleDelta(p.facing, target) * math.min(1.0, dt * 14);
    }

    // --- Jumping (coyote time + buffering + optional double jump) -------------
    if (input.jumpPressed) p.buffer = PhysicsConfig.jumpBuffer;
    if (p.grounded) {
      p.coyote = PhysicsConfig.coyoteTime;
      p.jumpsUsed = 0;
    } else {
      p.coyote -= dt;
    }
    if (p.buffer > 0) {
      if (p.coyote > 0 && p.jumpsUsed == 0) {
        p.vel.y = PhysicsConfig.jumpVelocity;
        p.grounded = false;
        p.ground = null;
        p.coyote = 0;
        p.buffer = 0;
        p.jumpsUsed = 1;
        _emit(WorldEventType.jump);
      } else if (doubleJumpEnabled && !p.grounded && p.jumpsUsed < 2 && input.jumpPressed) {
        p.vel.y = PhysicsConfig.doubleJumpVelocity;
        p.jumpsUsed = 2;
        p.buffer = 0;
        _emit(WorldEventType.doubleJump);
      }
    }
    p.buffer -= dt;

    // --- Gravity ---------------------------------------------------------------
    final gMul = p.lowGravity ? PhysicsConfig.lowGravityMultiplier : 1.0;
    p.vel.y -= PhysicsConfig.gravity * gMul * dt;
    if (p.vel.y < PhysicsConfig.terminalVelocity) p.vel.y = PhysicsConfig.terminalVelocity;

    // --- Move + collide, one axis at a time ------------------------------------
    final wasGrounded = p.grounded;
    _depenetrate();
    _moveAxis(0, p.vel.x * dt);
    _moveAxis(2, p.vel.z * dt);
    _moveVertical(p.vel.y * dt);

    if (!p.grounded) {
      p.airTime += dt;
    } else {
      if (!wasGrounded && p.airTime > 0.12) {
        p.landSquash = math.min(1.0, p.airTime);
        _emit(WorldEventType.land, value: p.airTime);
      }
      p.airTime = 0;
      p.stepDist += p.speedXZ * dt;
      if (p.stepDist > 1.6) {
        p.stepDist = 0;
        _emit(WorldEventType.step);
      }
      _surfaceEffects();
    }

    _hazards();
    if (!p.dead) _triggers();
  }

  void _surfaceEffects() {
    final p = player;
    final g = p.ground;
    if (g == null) return;
    switch (g.kind) {
      case BoxKind.bounce:
        p.vel.y = g.bouncePower;
        p.grounded = false;
        p.ground = null;
        p.jumpsUsed = 1;
        p.coyote = 0;
        _emit(WorldEventType.bounce);
      case BoxKind.boost:
        if (p.boost < PhysicsConfig.boostDuration - 0.2) {
          _emit(WorldEventType.boost);
        }
        p.boost = PhysicsConfig.boostDuration;
        final sp = PhysicsConfig.runSpeed * PhysicsConfig.boostMultiplier;
        // Keep the player's own direction if they are already running the pad's way.
        final along = p.vel.x * g.dirX + p.vel.z * g.dirZ;
        if (along < sp * 0.8) {
          p.vel.x = g.dirX * sp;
          p.vel.z = g.dirZ * sp;
        }
      case BoxKind.collapse:
        if (g.collapseTimer < 0 && g.downTimer <= 0) {
          g.collapseTimer = 0;
          _emit(WorldEventType.crumble, at: g.center.copy());
        }
      default:
        break;
    }
  }

  bool _blocks(Solid s) => s.active;

  /// Pushes the player out of solids that moved into them.
  void _depenetrate() {
    final p = player;
    p.syncBox();
    for (final s in solids) {
      if (!_blocks(s) || !s.box.overlaps(p.box, 0.001)) continue;
      final b = s.box;
      final up = b.maxY - p.box.minY;
      final down = p.box.maxY - b.minY;
      final px1 = b.maxX - p.box.minX, px2 = p.box.maxX - b.minX;
      final pz1 = b.maxZ - p.box.minZ, pz2 = p.box.maxZ - b.minZ;
      final m = [up, down, px1, px2, pz1, pz2].reduce(math.min);
      if (m == up || up < 0.35) {
        p.pos.y = b.maxY;
        if (p.vel.y < 0) p.vel.y = 0;
        p.grounded = true;
        p.ground = s;
      } else if (m == down) {
        p.pos.y = b.minY - PhysicsConfig.height;
        if (p.vel.y > 0) p.vel.y = 0;
      } else if (m == px1) {
        p.pos.x += px1;
      } else if (m == px2) {
        p.pos.x -= px2;
      } else if (m == pz1) {
        p.pos.z += pz1;
      } else {
        p.pos.z -= pz2;
      }
      p.syncBox();
    }
  }

  void _moveAxis(int axis, double d) {
    if (d == 0) return;
    final p = player;
    if (axis == 0) {
      p.pos.x += d;
    } else {
      p.pos.z += d;
    }
    p.syncBox();
    for (final s in solids) {
      if (!_blocks(s) || !s.box.overlaps(p.box, 0.0005)) continue;
      final b = s.box;
      // Walk up small lips (pads, platform edges) instead of stopping dead.
      final lip = b.maxY - p.pos.y;
      if (lip > 0 && lip <= PhysicsConfig.stepUp && p.vel.y <= 0.5) {
        p.pos.y = b.maxY;
        p.syncBox();
        if (!_overlapsAny()) {
          p.grounded = true;
          p.ground = s;
          if (p.vel.y < 0) p.vel.y = 0;
          continue;
        }
        p.pos.y = b.maxY - lip;
        p.syncBox();
      }
      if (axis == 0) {
        p.pos.x = d > 0 ? b.minX - PhysicsConfig.halfWidth - 0.0005 : b.maxX + PhysicsConfig.halfWidth + 0.0005;
        p.vel.x = 0;
      } else {
        p.pos.z = d > 0 ? b.minZ - PhysicsConfig.halfWidth - 0.0005 : b.maxZ + PhysicsConfig.halfWidth + 0.0005;
        p.vel.z = 0;
      }
      p.syncBox();
    }
  }

  bool _overlapsAny() {
    final p = player;
    for (final s in solids) {
      if (_blocks(s) && s.box.overlaps(p.box, 0.0005)) return true;
    }
    return false;
  }

  void _moveVertical(double d) {
    final p = player;
    p.pos.y += d;
    p.syncBox();
    var landed = false;
    Solid? on;
    for (final s in solids) {
      if (!_blocks(s) || !s.box.overlaps(p.box, 0.0005)) continue;
      final b = s.box;
      if (d <= 0) {
        if (b.maxY > p.pos.y) {
          p.pos.y = b.maxY;
          landed = true;
          on = s;
        }
      } else {
        p.pos.y = b.minY - PhysicsConfig.height - 0.0005;
        p.vel.y = 0;
      }
      p.syncBox();
    }
    if (landed) {
      if (p.vel.y < 0) p.vel.y = 0;
      p.grounded = true;
      p.ground = on;
    } else if (d < 0 || p.vel.y > 0) {
      // Still standing if a surface is right under the feet (e.g. stationary).
      p.grounded = false;
      p.ground = null;
    }
  }

  void kill(DeathCause cause) {
    final p = player;
    if (p.dead || p.finished) return;
    p.dead = true;
    p.vel.set(0, 0, 0);
    _emit(WorldEventType.death, cause: cause);
  }

  void _hazards() {
    final p = player;
    p.syncBox();
    if (p.pos.y < level.killY) return kill(DeathCause.fall);
    final ly = lavaY;
    if (ly != null && p.pos.y < ly) return kill(DeathCause.lava);
    for (final l in lava) {
      // Lava strips sit flush with the floor: touching the top kills.
      if (l.box.overlaps(p.box, -0.02)) {
        final b = l.box;
        if (p.pos.x > b.minX + 0.12 - PhysicsConfig.halfWidth && p.pos.x < b.maxX - 0.12 + PhysicsConfig.halfWidth &&
            p.pos.z > b.minZ + 0.12 - PhysicsConfig.halfWidth && p.pos.z < b.maxZ - 0.12 + PhysicsConfig.halfWidth) {
          return kill(DeathCause.lava);
        }
      }
    }
    for (final l in lasers) {
      if (!l.on) continue;
      if (l.box.overlaps(p.box, 0.06)) return kill(DeathCause.laser);
    }
    for (final s in solids) {
      if (s.faller && s.crushing && s.box.overlaps(p.box, 0.1)) return kill(DeathCause.crushed);
    }
    for (final s in spinners) {
      final h = s.hit(p.pos.x, p.pos.y, p.pos.z, PhysicsConfig.halfWidth, PhysicsConfig.height);
      if (h != null) {
        if (s.lethal) return kill(DeathCause.spinner);
        if (p.knock <= 0.15) {
          p.vel.x = h[0] * PhysicsConfig.knockbackSpeed;
          p.vel.z = h[1] * PhysicsConfig.knockbackSpeed;
          p.vel.y = math.max(p.vel.y, 6.5);
          p.grounded = false;
          p.ground = null;
          p.knock = 0.4;
          _emit(WorldEventType.knock);
        }
      }
    }
    for (final pd in pendulums) {
      if (pd.headBox.overlaps(p.box, 0.05)) {
        if (pd.lethal) return kill(DeathCause.spinner);
        if (p.knock <= 0.15) {
          final dir = pd.angVel >= 0 ? 1.0 : -1.0;
          p.vel.x = pd.alongX ? dir * PhysicsConfig.knockbackSpeed : p.vel.x * 0.3;
          p.vel.z = pd.alongX ? p.vel.z * 0.3 : dir * PhysicsConfig.knockbackSpeed;
          p.vel.y = math.max(p.vel.y, 7.0);
          p.grounded = false;
          p.ground = null;
          p.knock = 0.45;
          _emit(WorldEventType.knock);
        }
      }
    }
    final cd = countdown;
    if (cd != null) {
      countdown = cd - PhysicsConfig.dt;
      if (countdown! <= 0) {
        countdown = 0;
        return kill(DeathCause.timer);
      }
    }
  }

  void _triggers() {
    final p = player;
    final cx = p.pos.x, cy = p.pos.y + 0.9, cz = p.pos.z;
    for (final c in coins) {
      if (c.collected) continue;
      final dx = c.pos.x - cx, dy = c.pos.y - cy, dz = c.pos.z - cz;
      if (dx * dx + dy * dy + dz * dz < 1.1 * 1.1) {
        c.collected = true;
        c.collectedAt = time;
        _emit(WorldEventType.coin, at: c.pos.copy());
      }
    }
    for (final g in gems) {
      if (g.collected) continue;
      final dx = g.pos.x - cx, dy = g.pos.y - cy, dz = g.pos.z - cz;
      if (dx * dx + dy * dy + dz * dz < 1.25 * 1.25) {
        g.collected = true;
        g.collectedAt = time;
        _emit(WorldEventType.gem, at: g.pos.copy());
      }
    }
    for (final c in checkpoints) {
      final dx = c.pos.x - p.pos.x, dz = c.pos.z - p.pos.z;
      if (dx * dx + dz * dz < 1.7 * 1.7 && (p.pos.y - c.pos.y).abs() < 1.6) {
        final current = activeCheckpoint;
        if (current == null || c.index > current.index) {
          for (final o in checkpoints) {
            if (o.index <= c.index) o.active = true;
          }
          c.activatedAt = time;
          activeCheckpoint = c;
          if (c.timer != null) countdown = c.timer;
          _emit(WorldEventType.checkpoint, at: c.pos.copy(), value: c.index.toDouble());
        }
      }
    }
    final f = finish;
    if (f != null) {
      final dx = f.pos.x - p.pos.x, dz = f.pos.z - p.pos.z;
      if (dx * dx + dz * dz < 2.4 * 2.4 && p.pos.y > f.pos.y - 0.3 && p.pos.y < f.pos.y + 3) {
        p.finished = true;
        countdown = null;
        _emit(WorldEventType.finish, at: f.pos.copy());
      }
    }
    Hint? inside;
    for (final h in hints) {
      if (h.box.containsPoint(p.pos.x, p.pos.y + 0.5, p.pos.z)) {
        inside = h;
        break;
      }
    }
    if (inside != null && !_shownHints.contains(inside)) {
      _shownHints.add(inside);
      currentHint = inside;
      _emit(WorldEventType.hint, text: inside.text);
    }
  }

  /// Top of the highest active surface directly under the player (for the blob shadow).
  Solid? shadowSurface() {
    final p = player;
    Solid? best;
    for (final s in solids) {
      if (!s.active) continue;
      final b = s.box;
      if (p.pos.x < b.minX || p.pos.x > b.maxX || p.pos.z < b.minZ || p.pos.z > b.maxZ) continue;
      if (b.maxY > p.pos.y + 0.05) continue;
      if (best == null || b.maxY > best.box.maxY) best = s;
    }
    return best;
  }
}
