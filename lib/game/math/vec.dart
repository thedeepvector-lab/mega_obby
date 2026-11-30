import 'dart:math' as math;

/// Small, allocation-light 3D vector used by physics and rendering.
class Vec3 {
  double x, y, z;
  Vec3(this.x, this.y, this.z);
  Vec3.zero()
      : x = 0,
        y = 0,
        z = 0;
  factory Vec3.fromList(List<dynamic> l) => Vec3((l[0] as num).toDouble(), (l[1] as num).toDouble(), (l[2] as num).toDouble());

  Vec3 copy() => Vec3(x, y, z);
  void setFrom(Vec3 o) {
    x = o.x;
    y = o.y;
    z = o.z;
  }

  void set(double nx, double ny, double nz) {
    x = nx;
    y = ny;
    z = nz;
  }

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);
  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;
  double get length => math.sqrt(x * x + y * y + z * z);
  double get lengthXZ => math.sqrt(x * x + z * z);
  double distanceTo(Vec3 o) {
    final dx = x - o.x, dy = y - o.y, dz = z - o.z;
    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  Vec3 normalized() {
    final l = length;
    return l < 1e-9 ? Vec3(0, 0, 0) : Vec3(x / l, y / l, z / l);
  }

  static Vec3 lerp(Vec3 a, Vec3 b, double t) => Vec3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t);

  @override
  String toString() => '(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}, ${z.toStringAsFixed(2)})';
}

/// Row-major 3x3 rotation matrix.
class Mat3 {
  final List<double> m;
  Mat3(this.m);
  factory Mat3.identity() => Mat3([1, 0, 0, 0, 1, 0, 0, 0, 1]);

  factory Mat3.rotY(double a) {
    final c = math.cos(a), s = math.sin(a);
    // Rotates +Z (local forward) to (sin a, 0, cos a), matching the camera yaw convention.
    return Mat3([c, 0, s, 0, 1, 0, -s, 0, c]);
  }

  factory Mat3.rotX(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Mat3([1, 0, 0, 0, c, -s, 0, s, c]);
  }

  factory Mat3.rotZ(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Mat3([c, -s, 0, s, c, 0, 0, 0, 1]);
  }

  Mat3 operator *(Mat3 o) {
    final a = m, b = o.m;
    return Mat3([
      a[0] * b[0] + a[1] * b[3] + a[2] * b[6],
      a[0] * b[1] + a[1] * b[4] + a[2] * b[7],
      a[0] * b[2] + a[1] * b[5] + a[2] * b[8],
      a[3] * b[0] + a[4] * b[3] + a[5] * b[6],
      a[3] * b[1] + a[4] * b[4] + a[5] * b[7],
      a[3] * b[2] + a[4] * b[5] + a[5] * b[8],
      a[6] * b[0] + a[7] * b[3] + a[8] * b[6],
      a[6] * b[1] + a[7] * b[4] + a[8] * b[7],
      a[6] * b[2] + a[7] * b[5] + a[8] * b[8],
    ]);
  }

  Vec3 apply(double x, double y, double z) => Vec3(
        m[0] * x + m[1] * y + m[2] * z,
        m[3] * x + m[4] * y + m[5] * z,
        m[6] * x + m[7] * y + m[8] * z,
      );
}

/// Axis-aligned bounding box.
class Aabb {
  double minX, minY, minZ, maxX, maxY, maxZ;
  Aabb(this.minX, this.minY, this.minZ, this.maxX, this.maxY, this.maxZ);

  factory Aabb.centered(Vec3 c, Vec3 size) =>
      Aabb(c.x - size.x / 2, c.y - size.y / 2, c.z - size.z / 2, c.x + size.x / 2, c.y + size.y / 2, c.z + size.z / 2);

  void setCentered(double cx, double cy, double cz, double sx, double sy, double sz) {
    minX = cx - sx / 2;
    maxX = cx + sx / 2;
    minY = cy - sy / 2;
    maxY = cy + sy / 2;
    minZ = cz - sz / 2;
    maxZ = cz + sz / 2;
  }

  double get cx => (minX + maxX) / 2;
  double get cy => (minY + maxY) / 2;
  double get cz => (minZ + maxZ) / 2;
  double get sx => maxX - minX;
  double get sy => maxY - minY;
  double get sz => maxZ - minZ;

  bool overlaps(Aabb o, [double eps = 0]) =>
      minX < o.maxX - eps &&
      maxX > o.minX + eps &&
      minY < o.maxY - eps &&
      maxY > o.minY + eps &&
      minZ < o.maxZ - eps &&
      maxZ > o.minZ + eps;

  bool containsPoint(double x, double y, double z) => x >= minX && x <= maxX && y >= minY && y <= maxY && z >= minZ && z <= maxZ;

  /// Squared distance from a point to the box (0 when inside).
  double dist2(double x, double y, double z) {
    final dx = x < minX ? minX - x : (x > maxX ? x - maxX : 0.0);
    final dy = y < minY ? minY - y : (y > maxY ? y - maxY : 0.0);
    final dz = z < minZ ? minZ - z : (z > maxZ ? z - maxZ : 0.0);
    return dx * dx + dy * dy + dz * dz;
  }
}

double clampD(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

double lerpD(double a, double b, double t) => a + (b - a) * t;

/// Shortest signed angle from a to b.
double angleDelta(double a, double b) {
  var d = (b - a) % (2 * math.pi);
  if (d > math.pi) d -= 2 * math.pi;
  if (d < -math.pi) d += 2 * math.pi;
  return d;
}
