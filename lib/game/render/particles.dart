import 'dart:math' as math;

/// Lightweight world-space particle (coins, dust, trails, bursts).
class Particle {
  double x, y, z;
  double vx, vy, vz;
  double life;
  final double maxLife;
  final double size;
  final int color;
  final double gravity;
  final double drag;

  Particle(this.x, this.y, this.z, this.vx, this.vy, this.vz, this.maxLife, this.size, this.color,
      {this.gravity = 0, this.drag = 0})
      : life = maxLife;

  double get t => 1 - life / maxLife;
}

/// Fixed-capacity pool; the oldest particle is recycled when full so effects
/// never allocate unboundedly on low-end devices.
class ParticleSystem {
  final List<Particle> items = [];
  int capacity;
  final math.Random _rng = math.Random(4);

  ParticleSystem({this.capacity = 260});

  double rand(double a, double b) => a + _rng.nextDouble() * (b - a);

  void add(Particle p) {
    if (capacity <= 0) return;
    if (items.length >= capacity) items.removeAt(0);
    items.add(p);
  }

  void burst(double x, double y, double z, int color,
      {int count = 12, double speed = 4, double up = 3, double life = 0.6, double size = 0.12, double gravity = 9}) {
    for (var i = 0; i < count; i++) {
      final a = rand(0, math.pi * 2);
      final s = rand(0.4, 1) * speed;
      add(Particle(x, y, z, math.cos(a) * s, rand(0.3, 1) * up, math.sin(a) * s, life * rand(0.7, 1.2), size * rand(0.7, 1.3), color,
          gravity: gravity, drag: 1.5));
    }
  }

  void ring(double x, double y, double z, int color, {int count = 16, double speed = 5, double life = 0.45, double size = 0.1}) {
    for (var i = 0; i < count; i++) {
      final a = i / count * math.pi * 2;
      add(Particle(x, y, z, math.cos(a) * speed, 0.3, math.sin(a) * speed, life, size, color, drag: 4));
    }
  }

  void update(double dt) {
    for (var i = items.length - 1; i >= 0; i--) {
      final p = items[i];
      p.life -= dt;
      if (p.life <= 0) {
        items.removeAt(i);
        continue;
      }
      p.vy -= p.gravity * dt;
      if (p.drag > 0) {
        final k = math.max(0.0, 1 - p.drag * dt);
        p.vx *= k;
        p.vy *= p.gravity > 0 ? 1 : k;
        p.vz *= k;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.z += p.vz * dt;
    }
  }

  void clear() => items.clear();
}
