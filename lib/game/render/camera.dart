import 'dart:math' as math;
import 'dart:ui';

import '../math/vec.dart';

/// Third-person orbit camera with a perspective projection.
///
/// Conventions: yaw 0 looks along +Z, `right` is (cos yaw, 0, -sin yaw),
/// pitch > 0 looks down. Screen y grows downwards.
class Camera3D {
  double yaw = 0;
  double pitch = 0.42;
  double distance = 7.5;
  double fovY = 0.95;
  double near = 0.15;

  final Vec3 target = Vec3.zero();
  final Vec3 eye = Vec3.zero();

  // Basis vectors.
  double rx = 1, ry = 0, rz = 0;
  double ux = 0, uy = 1, uz = 0;
  double fx = 0, fy = 0, fz = 1;

  double focal = 500;
  double cx = 0, cy = 0;
  Size size = Size.zero;

  void setup(Size s) {
    size = s;
    final cp = math.cos(pitch), sp = math.sin(pitch);
    final cyw = math.cos(yaw), syw = math.sin(yaw);
    fx = syw * cp;
    fy = -sp;
    fz = cyw * cp;
    rx = cyw;
    ry = 0;
    rz = -syw;
    // up = fwd × right
    ux = fy * rz - fz * ry;
    uy = fz * rx - fx * rz;
    uz = fx * ry - fy * rx;
    eye.set(target.x - fx * distance, target.y - fy * distance, target.z - fz * distance);
    cx = s.width / 2;
    cy = s.height / 2;
    final ref = math.min(s.height, s.width * 0.75);
    focal = (ref / 2) / math.tan(fovY / 2);
  }

  /// World → camera space. Writes (x, y, z) into [out] at [o].
  void toCam(double x, double y, double z, List<double> out, int o) {
    final dx = x - eye.x, dy = y - eye.y, dz = z - eye.z;
    out[o] = dx * rx + dy * ry + dz * rz;
    out[o + 1] = dx * ux + dy * uy + dz * uz;
    out[o + 2] = dx * fx + dy * fy + dz * fz;
  }

  double camZ(double x, double y, double z) => (x - eye.x) * fx + (y - eye.y) * fy + (z - eye.z) * fz;

  /// Projects a camera-space point (must have z > near).
  double sx(double xc, double zc) => cx + focal * xc / zc;
  double sy(double yc, double zc) => cy - focal * yc / zc;

  /// Projects a world point; returns null when behind the near plane.
  Offset? project(double x, double y, double z) {
    final dx = x - eye.x, dy = y - eye.y, dz = z - eye.z;
    final zc = dx * fx + dy * fy + dz * fz;
    if (zc < near) return null;
    final xc = dx * rx + dy * ry + dz * rz;
    final yc = dx * ux + dy * uy + dz * uz;
    return Offset(cx + focal * xc / zc, cy - focal * yc / zc);
  }

  /// Screen-space y of the horizon.
  double get horizonY {
    // Direction to the horizon straight ahead.
    final hx = math.sin(yaw), hz = math.cos(yaw);
    final zc = hx * fx + hz * fz;
    final yc = hx * ux + hz * uz;
    if (zc <= 1e-4) return -1e4;
    return cy - focal * yc / zc;
  }

  /// Horizontal forward / right for camera-relative movement.
  double get forwardX => math.sin(yaw);
  double get forwardZ => math.cos(yaw);
  double get rightX => math.cos(yaw);
  double get rightZ => -math.sin(yaw);
}
