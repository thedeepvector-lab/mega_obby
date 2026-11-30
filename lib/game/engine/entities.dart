import 'dart:math' as math;
import 'dart:ui';

import '../math/vec.dart';
import 'level_data.dart';

Color parseHex(dynamic v, [Color fallback = const Color(0xFFCCCCCC)]) {
  if (v is! String || v.length < 7) return fallback;
  final n = int.tryParse(v.substring(1, 7), radix: 16);
  return n == null ? fallback : Color(0xFF000000 | n);
}

double _d(dynamic v, [double f = 0]) => v is num ? v.toDouble() : f;

enum BoxKind { solid, ice, lava, bounce, boost, collapse }

BoxKind _kind(String? k) => switch (k) {
      'ice' => BoxKind.ice,
      'lava' => BoxKind.lava,
      'bounce' => BoxKind.bounce,
      'boost' => BoxKind.boost,
      'collapse' => BoxKind.collapse,
      _ => BoxKind.solid,
    };

/// Anything the player can stand on or bump into: static platforms, movers,
/// crumbling platforms, pads and falling blocks.
class Solid {
  final int id;
  final BoxKind kind;
  final Vec3 size;
  final Vec3 center;
  final Vec3 home;
  final Color color;
  final Color? edge;
  final Aabb box;

  /// Movement over the last physics step (used to carry the player).
  final Vec3 delta = Vec3.zero();

  // Mover
  final Vec3? p2;
  final double period;
  final double phase;

  // Pads
  final double bouncePower;
  final double dirX, dirZ;

  // Crumbling platforms
  double collapseTimer = -1; // >=0 while shaking
  double downTimer = 0; // >0 while gone
  double fallOffset = 0;

  // Falling blocks
  final bool faller;
  final double fallHeight;
  bool crushing = false;

  Solid._({
    required this.id,
    required this.kind,
    required this.size,
    required this.center,
    required this.color,
    this.edge,
    this.p2,
    this.period = 0,
    this.phase = 0,
    this.bouncePower = 0,
    this.dirX = 0,
    this.dirZ = 1,
    this.faller = false,
    this.fallHeight = 0,
  })  : home = center.copy(),
        box = Aabb.centered(center, size);

  factory Solid.box(int id, Json j) {
    final d = j['d'] as List?;
    return Solid._(
      id: id,
      kind: _kind(j['k'] as String?),
      size: Vec3.fromList(j['s'] as List),
      center: Vec3.fromList(j['p'] as List),
      color: parseHex(j['c']),
      edge: j['e'] == null ? null : parseHex(j['e']),
      bouncePower: _d(j['v'], 17),
      dirX: d == null ? 0 : _d(d[0]),
      dirZ: d == null ? 1 : _d(d[1]),
    );
  }

  factory Solid.mover(int id, Json j) => Solid._(
        id: id,
        kind: BoxKind.solid,
        size: Vec3.fromList(j['s'] as List),
        center: Vec3.fromList(j['p'] as List),
        color: parseHex(j['c']),
        edge: j['e'] == null ? null : parseHex(j['e']),
        p2: Vec3.fromList(j['p2'] as List),
        period: _d(j['T'], 4),
        phase: _d(j['ph']),
      );

  /// A block that hovers, slams onto the course and rises again.
  factory Solid.faller(int id, Json j) {
    final p = Vec3.fromList(j['p'] as List);
    final s = Vec3.fromList(j['s'] as List);
    return Solid._(
      id: id,
      kind: BoxKind.solid,
      size: s,
      center: Vec3(p.x, p.y + s.y / 2, p.z),
      color: const Color(0xFFFF3B6B),
      edge: const Color(0xFFFFE53B),
      period: _d(j['T'], 2.6),
      phase: _d(j['ph']),
      faller: true,
      fallHeight: _d(j['hgt'], 6),
    );
  }

  bool get isMover => p2 != null;
  bool get isDynamic => isMover || faller || kind == BoxKind.collapse;

  /// Collidable right now (crumbled platforms and hovering blocks are not).
  bool get active {
    if (kind == BoxKind.collapse) return downTimer <= 0;
    if (faller) return !crushing;
    return true;
  }

  double get top => box.maxY;

  /// Faller cycle position in [0, 1).
  double fallerPhase(double t) => ((t + phase) / period) % 1.0;

  void update(double t, double dt) {
    final ox = center.x, oy = center.y, oz = center.z;
    if (isMover) {
      final k = 0.5 - 0.5 * math.cos(2 * math.pi * (t + phase) / period);
      center.set(lerpD(home.x, p2!.x, k), lerpD(home.y, p2!.y, k), lerpD(home.z, p2!.z, k));
    } else if (faller) {
      final u = fallerPhase(t);
      final groundY = home.y;
      double y;
      if (u < 0.55) {
        y = groundY + fallHeight;
        crushing = false;
      } else if (u < 0.63) {
        final k = (u - 0.55) / 0.08;
        y = groundY + fallHeight * (1 - k * k);
        crushing = true;
      } else if (u < 0.8) {
        y = groundY;
        crushing = false;
      } else {
        final k = (u - 0.8) / 0.2;
        y = groundY + fallHeight * k;
        crushing = false;
      }
      center.y = y;
    } else if (kind == BoxKind.collapse) {
      if (collapseTimer >= 0) {
        collapseTimer += dt;
        if (collapseTimer > 0.5) {
          collapseTimer = -1;
          downTimer = 2.8;
        }
      } else if (downTimer > 0) {
        downTimer -= dt;
        fallOffset += dt * 9;
        if (downTimer <= 0) {
          downTimer = 0;
          fallOffset = 0;
        }
      }
    }
    delta.set(center.x - ox, center.y - oy, center.z - oz);
    box.setCentered(center.x, center.y, center.z, size.x, size.y, size.z);
  }

  void reset() {
    collapseTimer = -1;
    downTimer = 0;
    fallOffset = 0;
  }

  /// Shake amount for crumbling platforms (render only).
  double get shake => collapseTimer >= 0 ? collapseTimer : 0;
}

/// Rotating bar(s) sweeping over a platform.
class Spinner {
  final Vec3 center;
  final double length, width, height, speed, phase;
  final bool lethal;
  final int arms;
  double angle = 0;

  Spinner(Json j)
      : center = Vec3.fromList(j['p'] as List),
        length = _d(j['len'], 6),
        width = _d(j['w'], 0.45),
        height = _d(j['h'], 0.45),
        speed = _d(j['spd'], 1.5),
        phase = _d(j['ph']),
        lethal = j['lethal'] == true,
        arms = (j['arms'] as num?)?.toInt() ?? 1;

  void update(double t) => angle = phase + speed * t;

  /// Returns the knockback direction (x, z) when the player box touches a bar, else null.
  List<double>? hit(double px, double py, double pz, double half, double height) {
    if (py > center.y + this.height / 2 || py + height < center.y - this.height / 2) return null;
    for (var a = 0; a < arms; a++) {
      final ang = angle + a * math.pi / 2;
      final dx = math.sin(ang), dz = math.cos(ang);
      final rx = px - center.x, rz = pz - center.z;
      var s = rx * dx + rz * dz;
      s = clampD(s, -length / 2, length / 2);
      final cx = dx * s, cz = dz * s;
      final ex = rx - cx, ez = rz - cz;
      final dist = math.sqrt(ex * ex + ez * ez);
      if (dist < half + width / 2) {
        // Tangential direction of the bar at the contact point.
        final sign = speed >= 0 ? 1.0 : -1.0;
        final side = s >= 0 ? 1.0 : -1.0;
        var kx = dz * sign * side, kz = -dx * sign * side;
        if (dist > 1e-4) {
          kx = kx * 0.6 + ex / dist * 0.4;
          kz = kz * 0.6 + ez / dist * 0.4;
        }
        final l = math.sqrt(kx * kx + kz * kz);
        return [kx / l, kz / l];
      }
    }
    return null;
  }
}

/// Hammer swinging under a pivot along the x or z axis.
class Pendulum {
  final Vec3 pivot;
  final double length, amp, period, phase;
  final bool alongX;
  final Vec3 head;
  final bool lethal;
  double angle = 0;
  double angVel = 0;
  final Aabb headBox = Aabb(0, 0, 0, 0, 0, 0);

  Pendulum(Json j)
      : pivot = Vec3.fromList(j['p'] as List),
        length = _d(j['len'], 5),
        amp = _d(j['amp'], 1),
        period = _d(j['T'], 2.6),
        phase = _d(j['ph']),
        alongX = j['ax'] == 'x',
        head = Vec3.fromList((j['head'] as List?) ?? const [1.5, 1.5, 1.5]),
        lethal = j['lethal'] == true;

  void update(double t) {
    final w = 2 * math.pi / period;
    angle = amp * math.sin(w * (t + phase));
    angVel = amp * w * math.cos(w * (t + phase));
    final hc = headCenter;
    headBox.setCentered(hc.x, hc.y, hc.z, head.x, head.y, head.z);
  }

  Vec3 get headCenter {
    final off = length * math.sin(angle);
    final y = pivot.y - length * math.cos(angle);
    return alongX ? Vec3(pivot.x + off, y, pivot.z) : Vec3(pivot.x, y, pivot.z + off);
  }
}

class Laser {
  final Aabb box;
  final double period, onFraction, phase;
  bool on = true;
  bool warning = false;

  Laser(Json j)
      : box = Aabb.centered(Vec3.fromList(j['p'] as List), Vec3.fromList(j['s'] as List)),
        period = _d(j['T'], 2.4),
        onFraction = _d(j['on'], 0.5),
        phase = _d(j['ph']);

  bool get alwaysOn => onFraction >= 1;

  void update(double t) {
    if (alwaysOn) {
      on = true;
      warning = false;
      return;
    }
    final u = ((t + phase) / period) % 1.0;
    on = u < onFraction;
    // Flicker during the last 0.35 s before switching on.
    final untilOn = (1.0 - u) * period;
    warning = !on && untilOn < 0.35;
  }
}

class Zone {
  final Aabb box;
  Zone(Json j) : box = Aabb.centered(Vec3.fromList(j['p'] as List), Vec3.fromList(j['s'] as List));
}

class Pickup {
  final Vec3 pos;
  final bool gem;
  bool collected = false;
  double collectedAt = 0;
  Pickup(this.pos, {this.gem = false});
}

class Checkpoint {
  final Vec3 pos;
  final double yaw;
  final int index;
  final double? timer;
  final double? lavaReset;
  bool active = false;
  double activatedAt = -10;

  Checkpoint(Json j)
      : pos = Vec3.fromList(j['p'] as List),
        yaw = _d(j['yaw']),
        index = (j['i'] as num?)?.toInt() ?? 0,
        timer = (j['timer'] as num?)?.toDouble(),
        lavaReset = (j['lava'] as num?)?.toDouble();
}

class Finish {
  final Vec3 pos;
  final double yaw;
  final double width;
  Finish(Json j)
      : pos = Vec3.fromList(j['p'] as List),
        yaw = _d(j['yaw']),
        width = _d(j['w'], 7);
}

class Hint {
  final Aabb box;
  final String text;
  Hint(Json j)
      : box = Aabb.centered(Vec3.fromList(j['p'] as List), Vec3.fromList(j['s'] as List)),
        text = j['text'] as String? ?? '';
}

class Decor {
  final String kind;
  final Vec3 center;
  final Vec3 size;
  final Color color;
  final Color? edge;
  Decor(Json j)
      : kind = j['k'] as String? ?? 'block',
        center = Vec3.fromList(j['p'] as List),
        size = Vec3.fromList(j['s'] as List),
        color = parseHex(j['c']),
        edge = j['e'] == null ? null : parseHex(j['e']);
}
