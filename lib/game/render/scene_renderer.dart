import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../engine/avatar_model.dart';
import '../engine/entities.dart';
import '../engine/physics_config.dart';
import '../engine/world.dart';
import '../engine/world_theme.dart';
import '../math/vec.dart';
import 'batch.dart';
import 'camera.dart';
import 'particles.dart';

enum _K { solid, lava, decor, spinner, pendulum, laserPost, coin, gem, cpPad, cpFlag, finishPart, finishPad, avatar, shadow, fallerShadow }

/// Top-face decorations; they double as colour-independent hazard cues.
enum TopPattern { none, lava, bounce, boost, crack, checker, ice, hazard, ring, grate }

class _Node {
  final _K kind;
  final Object? ref;
  final int sub;
  final double x0, y0, z0, x1, y1, z1;
  final bool overlay;
  double dist = 0;
  double sx0 = 0, sy0 = 0, sx1 = 0, sy1 = 0;
  final List<int> after = [];
  int indeg = 0;
  bool done = false;

  _Node(this.kind, this.ref, this.x0, this.y0, this.z0, this.x1, this.y1, this.z1, {this.sub = 0, this.overlay = false});
}

/// Options that change how much the renderer draws (graphics settings).
class RenderOptions {
  final bool highQuality;
  final bool hazardPatterns;
  final double drawDistance;
  const RenderOptions({this.highQuality = true, this.hazardPatterns = true, this.drawDistance = 115});
}

/// Painter's-algorithm renderer for box worlds.
///
/// Every visible object becomes a node with a world AABB. Nodes are ordered
/// with a separating-axis visibility test (exact for non-overlapping boxes)
/// and a topological sort, then drawn back-to-front into a single
/// `drawVertices` batch. Only translucent effects flush the batch.
class SceneRenderer {
  final Camera3D cam;
  final TriBatch batch = TriBatch();
  WorldTheme theme;
  RenderOptions options;

  // Scratch buffers.
  final Float64List _cw = Float64List(24);
  final Float64List _cc = Float64List(24);
  final List<double> _clipIn = List<double>.filled(48, 0);
  final List<double> _clipOut = List<double>.filled(48, 0);
  final List<double> _poly = List<double>.filled(32, 0);
  final List<int> _clipColIn = List<int>.filled(16, 0);
  final List<int> _clipColOut = List<int>.filled(16, 0);

  // Light direction (normalised).
  static final double _lx = 0.42, _ly = 0.84, _lz = -0.34;
  final Paint _fx = Paint()..isAntiAlias = true;
  final List<List<double>> _stars;

  int fogInt = 0;
  double _time = 0;

  SceneRenderer(this.cam, this.theme, {this.options = const RenderOptions()})
      : _stars = List.generate(70, (i) {
          final r = math.Random(i * 7919 + 13);
          return [r.nextDouble() * math.pi * 2, 0.05 + r.nextDouble() * 0.9, 0.5 + r.nextDouble() * 1.5];
        });

  // ------------------------------------------------------------------ colour
  int _shadeFor(int color, double nx, double ny, double nz, double fog, {double boost = 0}) {
    final d = nx * _lx + ny * _ly + nz * _lz;
    final k = theme.ambient + (1 - theme.ambient) * (d > 0 ? d : 0) + boost;
    final c = shadeArgb(color, k);
    return fog > 0 ? lerpArgb(c, fogInt, fog) : c;
  }

  double _fogAt(double dist) {
    final start = options.drawDistance * 0.35, end = options.drawDistance;
    if (dist <= start) return 0;
    final t = (dist - start) / (end - start);
    return t >= 1 ? 1 : t * t * (3 - 2 * t) * 0.92;
  }

  // ------------------------------------------------------------ primitives

  /// Clips a camera-space polygon (in [_clipIn], n points) against the near
  /// plane and projects it into [_poly]. Returns the projected point count.
  int _clipProject(int n) {
    final near = cam.near;
    var m = 0;
    for (var i = 0; i < n; i++) {
      final j = (i + 1) % n;
      final ax = _clipIn[i * 3], ay = _clipIn[i * 3 + 1], az = _clipIn[i * 3 + 2];
      final bx = _clipIn[j * 3], by = _clipIn[j * 3 + 1], bz = _clipIn[j * 3 + 2];
      final ain = az >= near, bin = bz >= near;
      if (ain) {
        _clipOut[m * 3] = ax;
        _clipOut[m * 3 + 1] = ay;
        _clipOut[m * 3 + 2] = az;
        _clipColOut[m] = _clipColIn[i];
        m++;
      }
      if (ain != bin) {
        final t = (near - az) / (bz - az);
        _clipOut[m * 3] = ax + (bx - ax) * t;
        _clipOut[m * 3 + 1] = ay + (by - ay) * t;
        _clipOut[m * 3 + 2] = near;
        _clipColOut[m] = lerpArgb(_clipColIn[i], _clipColIn[j], t);
        m++;
      }
    }
    for (var i = 0; i < m; i++) {
      final z = _clipOut[i * 3 + 2];
      _poly[i * 2] = cam.sx(_clipOut[i * 3], z);
      _poly[i * 2 + 1] = cam.sy(_clipOut[i * 3 + 1], z);
    }
    return m;
  }

  static const List<List<int>> _faces = [
    [2, 3, 7, 6], // +Y (top) — (minX,minZ),(maxX,minZ),(maxX,maxZ),(minX,maxZ)
    [0, 4, 5, 1], // -Y
    [1, 5, 7, 3], // +X
    [0, 2, 6, 4], // -X
    [4, 6, 7, 5], // +Z
    [0, 1, 3, 2], // -Z
  ];
  static const List<List<double>> _normals = [
    [0, 1, 0],
    [0, -1, 0],
    [1, 0, 0],
    [-1, 0, 0],
    [0, 0, 1],
    [0, 0, -1],
  ];

  // Current box transform for top-face patterns.
  double _bcx = 0, _bcy = 0, _bcz = 0, _bhy = 0;
  Mat3? _brot;

  /// Draws a (possibly rotated) box into the batch.
  ///
  /// Returns true when the top face was visible.
  bool box(double cx, double cy, double cz, double hx, double hy, double hz, int color,
      {Mat3? rot, int? top, int? edge, TopPattern pattern = TopPattern.none, double param = 0, double glow = 0, bool outline = true}) {
    final dist = math.sqrt((cx - cam.eye.x) * (cx - cam.eye.x) + (cy - cam.eye.y) * (cy - cam.eye.y) + (cz - cam.eye.z) * (cz - cam.eye.z));
    final fog = _fogAt(dist);
    // Corners.
    for (var i = 0; i < 8; i++) {
      final lx = (i & 1) != 0 ? hx : -hx;
      final ly = (i & 2) != 0 ? hy : -hy;
      final lz = (i & 4) != 0 ? hz : -hz;
      double wx, wy, wz;
      if (rot == null) {
        wx = cx + lx;
        wy = cy + ly;
        wz = cz + lz;
      } else {
        final m = rot.m;
        wx = cx + m[0] * lx + m[1] * ly + m[2] * lz;
        wy = cy + m[3] * lx + m[4] * ly + m[5] * lz;
        wz = cz + m[6] * lx + m[7] * ly + m[8] * lz;
      }
      _cw[i * 3] = wx;
      _cw[i * 3 + 1] = wy;
      _cw[i * 3 + 2] = wz;
      cam.toCam(wx, wy, wz, _cc, i * 3);
    }
    var topVisible = false;
    var topInFront = false;
    final visible = List<bool>.filled(6, false);
    for (var f = 0; f < 6; f++) {
      final nl = _normals[f];
      double nx = nl[0], ny = nl[1], nz = nl[2];
      if (rot != null) {
        final m = rot.m;
        final tx = m[0] * nx + m[1] * ny + m[2] * nz;
        final ty = m[3] * nx + m[4] * ny + m[5] * nz;
        final tz = m[6] * nx + m[7] * ny + m[8] * nz;
        nx = tx;
        ny = ty;
        nz = tz;
      }
      final idx = _faces[f];
      final fcx = (_cw[idx[0] * 3] + _cw[idx[2] * 3]) / 2;
      final fcy = (_cw[idx[0] * 3 + 1] + _cw[idx[2] * 3 + 1]) / 2;
      final fcz = (_cw[idx[0] * 3 + 2] + _cw[idx[2] * 3 + 2]) / 2;
      final facing = nx * (cam.eye.x - fcx) + ny * (cam.eye.y - fcy) + nz * (cam.eye.z - fcz);
      if (facing <= 0) continue;
      var allFront = true;
      var anyFront = false;
      for (var k = 0; k < 4; k++) {
        final z = _cc[idx[k] * 3 + 2];
        _clipIn[k * 3] = _cc[idx[k] * 3];
        _clipIn[k * 3 + 1] = _cc[idx[k] * 3 + 1];
        _clipIn[k * 3 + 2] = z;
        if (z < cam.near) {
          allFront = false;
        } else {
          anyFront = true;
        }
      }
      if (!anyFront) continue;
      visible[f] = true;
      final base = (f == 0 && top != null) ? top : color;
      final c = _shadeFor(base, nx, ny, nz, fog, boost: f == 0 ? 0.05 + glow : glow);
      for (var k = 0; k < 4; k++) {
        _clipColIn[k] = c;
      }
      final n = _clipProject(4);
      if (n >= 3) batch.poly(_poly, n, c);
      if (f == 0) {
        topVisible = true;
        topInFront = allFront;
      }
    }
    // Top-face pattern (only when the whole face is in front of the camera).
    if (pattern != TopPattern.none && topVisible && topInFront && fog < 0.9) {
      _bcx = cx;
      _bcy = cy;
      _bcz = cz;
      _bhy = hy;
      _brot = rot;
      _pattern(pattern, hx, hz, top ?? color, fog, param);
    }
    // Edges: neon glow or a soft outline to keep shapes readable.
    if (edge != null || (outline && options.highQuality && dist < 60)) {
      final ec = edge != null ? lerpArgb(edge, fogInt, fog * 0.7) : lerpArgb(shadeArgb(top ?? color, 0.72), fogInt, fog);
      final w = edge != null ? math.max(1.2, 2.2 * 30 / (dist + 10)) : 1.0;
      for (var f = 0; f < 6; f++) {
        if (!visible[f]) continue;
        if (edge == null && f != 0) continue;
        final idx = _faces[f];
        for (var k = 0; k < 4; k++) {
          final a = idx[k], b = idx[(k + 1) % 4];
          final az = _cc[a * 3 + 2], bz = _cc[b * 3 + 2];
          if (az < cam.near || bz < cam.near) continue;
          final ax = cam.sx(_cc[a * 3], az), ay = cam.sy(_cc[a * 3 + 1], az);
          final bx = cam.sx(_cc[b * 3], bz), by = cam.sy(_cc[b * 3 + 1], bz);
          if (edge != null && options.highQuality) batch.line(ax, ay, bx, by, w * 2.6, lerpArgb(_shadeFor(color, 0, 1, 0, fog), ec, 0.45));
          batch.line(ax, ay, bx, by, w, ec);
        }
      }
    }
    return topVisible;
  }

  /// Local top-plane point (u along local X, v along local Z) → screen.
  bool _tp(double u, double v, List<double> out, int o, [double lift = 0.004]) {
    double wx, wy, wz;
    final r = _brot;
    if (r == null) {
      wx = _bcx + u;
      wy = _bcy + _bhy + lift;
      wz = _bcz + v;
    } else {
      final m = r.m;
      final ly = _bhy + lift;
      wx = _bcx + m[0] * u + m[1] * ly + m[2] * v;
      wy = _bcy + m[3] * u + m[4] * ly + m[5] * v;
      wz = _bcz + m[6] * u + m[7] * ly + m[8] * v;
    }
    final dx = wx - cam.eye.x, dy = wy - cam.eye.y, dz = wz - cam.eye.z;
    final zc = dx * cam.fx + dy * cam.fy + dz * cam.fz;
    if (zc < cam.near) return false;
    out[o] = cam.cx + cam.focal * (dx * cam.rx + dy * cam.ry + dz * cam.rz) / zc;
    out[o + 1] = cam.cy - cam.focal * (dx * cam.ux + dy * cam.uy + dz * cam.uz) / zc;
    return true;
  }

  final List<double> _q = List<double>.filled(8, 0);

  void _topQuad(double u0, double v0, double u1, double v1, double u2, double v2, double u3, double v3, int c) {
    if (!_tp(u0, v0, _q, 0) || !_tp(u1, v1, _q, 2) || !_tp(u2, v2, _q, 4) || !_tp(u3, v3, _q, 6)) return;
    batch.quad(_q[0], _q[1], _q[2], _q[3], _q[4], _q[5], _q[6], _q[7], c);
  }

  void _topRect(double u0, double v0, double u1, double v1, int c) => _topQuad(u0, v0, u1, v0, u1, v1, u0, v1, c);

  /// Thick line on the top plane (world-space width).
  void _topLine(double u0, double v0, double u1, double v1, double w, int c) {
    var du = u1 - u0, dv = v1 - v0;
    final l = math.sqrt(du * du + dv * dv);
    if (l < 1e-5) return;
    du /= l;
    dv /= l;
    final nu = -dv * w / 2, nv = du * w / 2;
    _topQuad(u0 + nu, v0 + nv, u1 + nu, v1 + nv, u1 - nu, v1 - nv, u0 - nu, v0 - nv, c);
  }

  void _pattern(TopPattern p, double hx, double hz, int base, double fog, double param) {
    int sh(int c) => _shadeFor(c, 0, 1, 0, fog, boost: 0.05);
    switch (p) {
      case TopPattern.lava:
        final dark = sh(0xFF9C1C0A);
        final along = hx >= hz;
        final len = along ? hx : hz;
        final wid = along ? hz : hx;
        final off = (_time * 0.6) % 0.9;
        for (var s = -len - 0.9 + off; s < len; s += 0.9) {
          final a = math.max(-len, s), b = math.min(len, s + 0.32);
          if (b <= a) continue;
          if (along) {
            _topQuad(a, -wid, b, -wid, math.min(len, b + 0.25), wid, math.min(len, a + 0.25), wid, dark);
          } else {
            _topQuad(-wid, a, -wid, b, wid, math.min(len, b + 0.25), wid, math.min(len, a + 0.25), dark);
          }
        }
      case TopPattern.bounce:
        final c = sh(0xFFFFFFFF);
        final r = math.min(hx, hz) * 0.75;
        _topLine(-r, -r, r, -r, 0.12, c);
        _topLine(r, -r, r, r, 0.12, c);
        _topLine(r, r, -r, r, 0.12, c);
        _topLine(-r, r, -r, -r, 0.12, c);
        final s = 0.18 + 0.06 * math.sin(_time * 8);
        _topRect(-s, -s, s, s, c);
      case TopPattern.boost:
        // param encodes the direction as an angle.
        final c = sh(0xFFFFF2B0);
        final dx = math.sin(param), dz = math.cos(param);
        final rx = dz, rz = -dx;
        final phase = (_time * 2.5) % 1.0;
        for (var i = -1; i <= 1; i++) {
          final t = (i + phase - 0.5) * math.min(hx, hz) * 0.7;
          final tipU = dx * (t + 0.35), tipV = dz * (t + 0.35);
          final w = math.min(hx, hz) * 0.6;
          _topLine(tipU, tipV, dx * t + rx * w, dz * t + rz * w, 0.14, c);
          _topLine(tipU, tipV, dx * t - rx * w, dz * t - rz * w, 0.14, c);
        }
      case TopPattern.crack:
        final c = sh(0xFF3B2414);
        _topLine(-hx * 0.8, -hz * 0.2, -hx * 0.2, hz * 0.1, 0.07, c);
        _topLine(-hx * 0.2, hz * 0.1, hx * 0.3, -hz * 0.3, 0.07, c);
        _topLine(hx * 0.3, -hz * 0.3, hx * 0.85, hz * 0.4, 0.07, c);
        _topLine(-hx * 0.2, hz * 0.1, -hx * 0.05, hz * 0.8, 0.06, c);
        _topLine(hx * 0.3, -hz * 0.3, hx * 0.15, -hz * 0.85, 0.06, c);
      case TopPattern.checker:
        final a = sh(0xFF1B1E24), b = sh(0xFFFFFFFF);
        const n = 6;
        for (var i = 0; i < n; i++) {
          for (var j = 0; j < n; j++) {
            final u0 = -hx + 2 * hx * i / n, u1 = -hx + 2 * hx * (i + 1) / n;
            final v0 = -hz + 2 * hz * j / n, v1 = -hz + 2 * hz * (j + 1) / n;
            _topRect(u0, v0, u1, v1, (i + j).isEven ? a : b);
          }
        }
      case TopPattern.ice:
        final c = sh(0xFFFFFFFF);
        for (var i = -2; i <= 2; i++) {
          final u = i * hx * 0.38;
          _topLine(u - hx * 0.12, -hz * 0.85, u + hx * 0.12, hz * 0.85, 0.08, c);
        }
      case TopPattern.hazard:
        final y = sh(0xFFFFD23F), k = sh(0xFF1B1E24);
        final len = hz;
        _topRect(-hx, -len, hx, len, y);
        for (var s = -len; s < len; s += 0.6) {
          _topQuad(-hx, s, -hx, math.min(len, s + 0.25), hx, math.min(len, s + 0.45), hx, math.min(len, s + 0.2), k);
        }
      case TopPattern.ring:
        final c = sh(param > 0 ? 0xFF3CF06E : 0xFFFFFFFF);
        final r = math.min(hx, hz) * 0.8;
        const seg = 16;
        for (var i = 0; i < seg; i++) {
          final a0 = i / seg * math.pi * 2, a1 = (i + 1) / seg * math.pi * 2;
          _topLine(math.cos(a0) * r, math.sin(a0) * r, math.cos(a1) * r, math.sin(a1) * r, 0.14, c);
        }
      case TopPattern.grate:
        final c = sh(shadeArgb(base, 0.8));
        for (var u = -hx + 0.5; u < hx; u += 1.0) {
          _topLine(u, -hz + 0.1, u, hz - 0.1, 0.05, c);
        }
      case TopPattern.none:
        break;
    }
  }

  // ------------------------------------------------------------ background
  void _background(Canvas canvas, Size size, double floorY) {
    final hy = cam.horizonY;
    final skyEnd = clampD(hy, 1, size.height);
    final rect = Offset.zero & size;
    _fx
      ..shader = Gradient.linear(Offset(0, math.min(0.0, hy - size.height)), Offset(0, skyEnd), [theme.skyTop, theme.skyBottom])
      ..color = const Color(0xFFFFFFFF);
    canvas.drawRect(rect, _fx);
    _fx.shader = null;
    if (hy < size.height) {
      _fx.color = colorOf(fogInt);
      canvas.drawRect(Rect.fromLTRB(0, math.max(0, hy), size.width, size.height), _fx);
    }
    // Sun / moon glow.
    final sunDir = Vec3(0.55, 0.32, 0.77).normalized();
    final sp = _projectDir(sunDir.x, sunDir.y, sunDir.z);
    if (sp != null) {
      final r = size.height * 0.09;
      _fx.shader = Gradient.radial(sp, r * 4, [theme.sun.withOpacity(0.55), theme.sun.withOpacity(0.0)]);
      canvas.drawCircle(sp, r * 4, _fx);
      _fx.shader = null;
      _fx.color = theme.sun;
      canvas.drawCircle(sp, r, _fx);
    }
    // Sky details.
    if (theme.floorKind == FloorKind.grid) {
      _fx.color = const Color(0xCCFFFFFF);
      for (final s in _stars) {
        final el = s[1] * 0.9;
        final p = _projectDir(math.cos(s[0]) * math.cos(el), math.sin(el), math.sin(s[0]) * math.cos(el));
        if (p == null || p.dy > hy) continue;
        final tw = 0.6 + 0.4 * math.sin(_time * s[2] * 2 + s[0] * 10);
        canvas.drawCircle(p, s[2] * tw, _fx);
      }
    } else if (theme.floorKind == FloorKind.clouds) {
      _fx.color = const Color(0xB3FFFFFF);
      for (var i = 0; i < 12; i++) {
        final a = i / 12 * math.pi * 2 + 0.3;
        final el = 0.06 + (i % 3) * 0.05;
        final p = _projectDir(math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el));
        if (p == null) continue;
        final w = size.height * (0.12 + (i % 4) * 0.03);
        canvas.drawOval(Rect.fromCenter(center: p, width: w * 2.2, height: w * 0.55), _fx);
        canvas.drawOval(Rect.fromCenter(center: p.translate(-w * 0.4, -w * 0.18), width: w, height: w * 0.6), _fx);
        canvas.drawOval(Rect.fromCenter(center: p.translate(w * 0.35, -w * 0.12), width: w * 1.1, height: w * 0.5), _fx);
      }
    }
    _floor(canvas, floorY);
  }

  Offset? _projectDir(double dx, double dy, double dz) {
    final zc = dx * cam.fx + dy * cam.fy + dz * cam.fz;
    if (zc <= 0.05) return null;
    final xc = dx * cam.rx + dy * cam.ry + dz * cam.rz;
    final yc = dx * cam.ux + dy * cam.uy + dz * cam.uz;
    return Offset(cam.cx + cam.focal * xc / zc, cam.cy - cam.focal * yc / zc);
  }

  int _floorColor(double x, double z, double dist) {
    final fl = argb(theme.floor), acc = argb(theme.floorAccent);
    int c;
    switch (theme.floorKind) {
      case FloorKind.lava:
        final n = 0.5 + 0.5 * math.sin(x * 0.11 + _time * 0.9) * math.cos(z * 0.09 - _time * 0.7);
        c = lerpArgb(fl, acc, n * 0.75);
      case FloorKind.clouds:
        final n = 0.5 + 0.5 * math.sin(x * 0.07) * math.cos(z * 0.06 + _time * 0.05);
        c = lerpArgb(fl, acc, n);
      case FloorKind.grid:
        c = fl;
    }
    return lerpArgb(c, fogInt, clampD(dist / (options.drawDistance * 1.6), 0, 1));
  }

  void _floor(Canvas canvas, double floorY) {
    const n = 14;
    const span = 280.0;
    final ox = (cam.eye.x / 20).floorToDouble() * 20 - span / 2;
    final oz = (cam.eye.z / 20).floorToDouble() * 20 - span / 2;
    const cell = span / n;
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        final x0 = ox + i * cell, z0 = oz + j * cell;
        final xs = [x0, x0 + cell, x0 + cell, x0];
        final zs = [z0, z0, z0 + cell, z0 + cell];
        var anyFront = false;
        for (var k = 0; k < 4; k++) {
          cam.toCam(xs[k], floorY, zs[k], _clipIn, k * 3);
          if (_clipIn[k * 3 + 2] >= cam.near) anyFront = true;
          final dx = xs[k] - cam.eye.x, dz = zs[k] - cam.eye.z;
          _clipColIn[k] = _floorColor(xs[k], zs[k], math.sqrt(dx * dx + dz * dz));
        }
        if (!anyFront) continue;
        final m = _clipProject(4);
        for (var t = 1; t < m - 1; t++) {
          batch.tri(_poly[0], _poly[1], _poly[t * 2], _poly[t * 2 + 1], _poly[t * 2 + 2], _poly[t * 2 + 3], _clipColOut[0], _clipColOut[t],
              _clipColOut[t + 1]);
        }
      }
    }
    if (theme.floorKind == FloorKind.grid) {
      final acc = argb(theme.floorAccent);
      for (var k = 0; k <= n; k++) {
        final a = ox + k * cell;
        _floorLine(a, oz, a, oz + span, floorY, acc);
        _floorLine(ox, a - ox + oz, ox + span, a - ox + oz, floorY, acc);
      }
    }
    batch.flush(canvas);
  }

  void _floorLine(double x0, double z0, double x1, double z1, double y, int c) {
    // Split into segments so fog varies along the line.
    const segs = 8;
    for (var s = 0; s < segs; s++) {
      final ax = x0 + (x1 - x0) * s / segs, az = z0 + (z1 - z0) * s / segs;
      final bx = x0 + (x1 - x0) * (s + 1) / segs, bz = z0 + (z1 - z0) * (s + 1) / segs;
      final pa = cam.project(ax, y, az), pb = cam.project(bx, y, bz);
      if (pa == null || pb == null) continue;
      final d = math.sqrt(((ax + bx) / 2 - cam.eye.x) * ((ax + bx) / 2 - cam.eye.x) + ((az + bz) / 2 - cam.eye.z) * ((az + bz) / 2 - cam.eye.z));
      batch.line(pa.dx, pa.dy, pb.dx, pb.dy, 1.4, lerpArgb(c, fogInt, clampD(d / (options.drawDistance * 1.4), 0, 1)));
    }
  }

  // ------------------------------------------------------------ main entry
  /// Renders [world] (or, when null, just [extraParts] as a showcase scene).
  void render(
    Canvas canvas,
    Size size, {
    GameWorld? world,
    List<AvatarPart>? avatar,
    AvatarLook? look,
    ParticleSystem? particles,
    required double time,
    double floorY = -30,
    bool drawBackground = true,
  }) {
    _time = time;
    batch.resetStats();
    fogInt = argb(theme.fog);
    cam.setup(size);
    final fy = world == null ? floorY : (world.lavaY ?? world.level.killY + 2.5);
    if (drawBackground) _background(canvas, size, fy);

    final nodes = <_Node>[];
    if (world != null) {
      _zones(canvas, world);
      _collect(world, nodes, avatar);
    } else if (avatar != null && avatar.isNotEmpty) {
      nodes.add(_Node(_K.avatar, avatar, -1, -0.1, -1, 1, 2.6, 1));
    }
    final order = _sort(nodes, size);
    for (final n in order) {
      _drawNode(canvas, n, world);
    }
    batch.flush(canvas);
    if (particles != null) _particles(canvas, particles);
  }

  void _zones(Canvas canvas, GameWorld w) {
    if (w.zones.isEmpty) return;
    for (final z in w.zones) {
      final b = z.box;
      final d = math.sqrt(math.pow(b.cx - cam.eye.x, 2) + math.pow(b.cz - cam.eye.z, 2));
      if (d > options.drawDistance + 30) continue;
      // Draw only the floor and ceiling of the zone as soft purple planes.
      for (final y in [b.minY, b.maxY]) {
        final pts = <Offset>[];
        var ok = true;
        for (final c in [
          [b.minX, b.minZ],
          [b.maxX, b.minZ],
          [b.maxX, b.maxZ],
          [b.minX, b.maxZ]
        ]) {
          final p = cam.project(c[0], y, c[1]);
          if (p == null) {
            ok = false;
            break;
          }
          pts.add(p);
        }
        if (!ok) continue;
        _fx
          ..shader = null
          ..color = const Color(0x22B07CFF);
        canvas.drawPath(Path()..addPolygon(pts, true), _fx);
      }
    }
  }

  void _collect(GameWorld w, List<_Node> nodes, List<AvatarPart>? avatar) {
    final ex = cam.eye.x, ez = cam.eye.z;
    final maxD = options.drawDistance;
    bool near(double x0, double z0, double x1, double z1, [double extra = 0]) {
      final dx = ex < x0 ? x0 - ex : (ex > x1 ? ex - x1 : 0.0);
      final dz = ez < z0 ? z0 - ez : (ez > z1 ? ez - z1 : 0.0);
      return dx * dx + dz * dz < (maxD + extra) * (maxD + extra);
    }

    for (final s in w.solids) {
      final b = s.box;
      if (!near(b.minX, b.minZ, b.maxX, b.maxZ)) continue;
      if (s.kind == BoxKind.collapse && s.downTimer > 0 && s.fallOffset > 12) continue;
      final drop = s.kind == BoxKind.collapse ? s.fallOffset : 0.0;
      nodes.add(_Node(_K.solid, s, b.minX, b.minY - drop, b.minZ, b.maxX, b.maxY - drop, b.maxZ, overlay: s.size.y < 0.25));
      if (s.faller && w.time >= 0) {
        final u = s.fallerPhase(w.time);
        if (u < 0.63) {
          final gy = s.home.y - s.size.y / 2;
          nodes.add(_Node(_K.fallerShadow, s, b.minX, gy - 0.02, b.minZ, b.maxX, gy + 0.03, b.maxZ, overlay: true));
        }
      }
    }
    for (final s in w.lava) {
      final b = s.box;
      if (!near(b.minX, b.minZ, b.maxX, b.maxZ)) continue;
      nodes.add(_Node(_K.lava, s, b.minX, b.minY, b.minZ, b.maxX, b.maxY, b.maxZ, overlay: true));
    }
    for (final d in w.decor) {
      final hx = d.size.x / 2, hz = d.size.z / 2;
      if (!near(d.center.x - hx, d.center.z - hz, d.center.x + hx, d.center.z + hz, 40)) continue;
      final extraTop = d.kind == 'island' ? 3.0 : 0.0;
      nodes.add(_Node(_K.decor, d, d.center.x - hx, d.center.y - d.size.y / 2, d.center.z - hz, d.center.x + hx,
          d.center.y + d.size.y / 2 + extraTop, d.center.z + hz));
    }
    for (final sp in w.spinners) {
      if (!near(sp.center.x - sp.length, sp.center.z - sp.length, sp.center.x + sp.length, sp.center.z + sp.length)) continue;
      for (var a = 0; a < sp.arms; a++) {
        final ang = sp.angle + a * math.pi / 2;
        final ex2 = (math.sin(ang) * sp.length / 2).abs() + (math.cos(ang) * sp.width / 2).abs();
        final ez2 = (math.cos(ang) * sp.length / 2).abs() + (math.sin(ang) * sp.width / 2).abs();
        nodes.add(_Node(_K.spinner, sp, sp.center.x - ex2, sp.center.y - sp.height / 2, sp.center.z - ez2, sp.center.x + ex2,
            sp.center.y + sp.height / 2, sp.center.z + ez2,
            sub: a));
      }
    }
    for (final p in w.pendulums) {
      if (!near(p.pivot.x - 6, p.pivot.z - 6, p.pivot.x + 6, p.pivot.z + 6)) continue;
      final h = p.headBox;
      final x0 = math.min(h.minX, p.pivot.x - 0.2), x1 = math.max(h.maxX, p.pivot.x + 0.2);
      final z0 = math.min(h.minZ, p.pivot.z - 0.2), z1 = math.max(h.maxZ, p.pivot.z + 0.2);
      nodes.add(_Node(_K.pendulum, p, x0, h.minY, z0, x1, p.pivot.y, z1));
    }
    for (final l in w.lasers) {
      final b = l.box;
      if (!near(b.minX, b.minZ, b.maxX, b.maxZ)) continue;
      // Two emitter posts at the ends of the gate.
      final alongX = b.sx > b.sz;
      for (final end in [0, 1]) {
        final px = alongX ? (end == 0 ? b.minX - 0.12 : b.maxX + 0.12) : b.cx;
        final pz = alongX ? b.cz : (end == 0 ? b.minZ - 0.12 : b.maxZ + 0.12);
        nodes.add(_Node(_K.laserPost, l, px - 0.12, b.minY - 0.05, pz - 0.12, px + 0.12, b.maxY + 0.1, pz + 0.12, sub: end));
      }
    }
    for (final c in w.coins) {
      if (c.collected) continue;
      if (!near(c.pos.x, c.pos.z, c.pos.x, c.pos.z)) continue;
      nodes.add(_Node(_K.coin, c, c.pos.x - 0.35, c.pos.y - 0.35, c.pos.z - 0.35, c.pos.x + 0.35, c.pos.y + 0.35, c.pos.z + 0.35));
    }
    for (final g in w.gems) {
      if (g.collected) continue;
      nodes.add(_Node(_K.gem, g, g.pos.x - 0.4, g.pos.y - 0.5, g.pos.z - 0.4, g.pos.x + 0.4, g.pos.y + 0.5, g.pos.z + 0.4));
    }
    for (final c in w.checkpoints) {
      if (!near(c.pos.x, c.pos.z, c.pos.x, c.pos.z)) continue;
      nodes.add(_Node(_K.cpPad, c, c.pos.x - 1.1, c.pos.y - 0.02, c.pos.z - 1.1, c.pos.x + 1.1, c.pos.y + 0.04, c.pos.z + 1.1, overlay: true));
      nodes.add(_Node(_K.cpFlag, c, c.pos.x - 1.25, c.pos.y + 0.04, c.pos.z - 1.25, c.pos.x + 1.25, c.pos.y + 2.8, c.pos.z + 1.25));
    }
    final f = w.finish;
    if (f != null && near(f.pos.x - 5, f.pos.z - 5, f.pos.x + 5, f.pos.z + 5)) {
      final rx = math.cos(f.yaw), rz = -math.sin(f.yaw);
      final half = f.width / 2 - 0.5;
      for (final side in [-1.0, 1.0]) {
        final px = f.pos.x + rx * half * side, pz = f.pos.z + rz * half * side;
        nodes.add(_Node(_K.finishPart, f, px - 0.3, f.pos.y, pz - 0.3, px + 0.3, f.pos.y + 4.2, pz + 0.3, sub: side < 0 ? 0 : 1));
      }
      final bx0 = math.min(f.pos.x - rx * half, f.pos.x + rx * half) - (rz.abs() > 0.5 ? 0.3 : 0.3);
      final bx1 = math.max(f.pos.x - rx * half, f.pos.x + rx * half) + 0.3;
      final bz0 = math.min(f.pos.z - rz * half, f.pos.z + rz * half) - 0.3;
      final bz1 = math.max(f.pos.z - rz * half, f.pos.z + rz * half) + 0.3;
      nodes.add(_Node(_K.finishPart, f, bx0, f.pos.y + 4.2, bz0, bx1, f.pos.y + 5.0, bz1, sub: 2));
      final hw = f.width / 2 - 1.0;
      nodes.add(_Node(_K.finishPad, f, f.pos.x - hw, f.pos.y - 0.02, f.pos.z - hw, f.pos.x + hw, f.pos.y + 0.03, f.pos.z + hw, overlay: true));
    }
    // Player + blob shadow.
    final pl = w.player;
    if (avatar != null && avatar.isNotEmpty) {
      nodes.add(_Node(_K.avatar, avatar, pl.pos.x - 0.75, pl.pos.y + 0.002, pl.pos.z - 0.75, pl.pos.x + 0.75, pl.pos.y + 2.5, pl.pos.z + 0.75));
      final s = w.shadowSurface();
      if (s != null && !pl.dead) {
        final y = s.box.maxY;
        nodes.add(_Node(_K.shadow, pl, pl.pos.x - 0.5, y - 0.01, pl.pos.z - 0.5, pl.pos.x + 0.5, y + 0.02, pl.pos.z + 0.5, overlay: true));
      }
    }
  }

  // ------------------------------------------------------------ sorting
  List<_Node> _sort(List<_Node> nodes, Size size) {
    final ex = cam.eye.x, ey = cam.eye.y, ez = cam.eye.z;
    final vis = <_Node>[];
    final cc = List<double>.filled(3, 0);
    for (final n in nodes) {
      var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
      var anyFront = false, anyBehind = false;
      for (var i = 0; i < 8; i++) {
        final x = (i & 1) != 0 ? n.x1 : n.x0;
        final y = (i & 2) != 0 ? n.y1 : n.y0;
        final z = (i & 4) != 0 ? n.z1 : n.z0;
        cam.toCam(x, y, z, cc, 0);
        if (cc[2] < cam.near) {
          anyBehind = true;
          continue;
        }
        anyFront = true;
        final sx = cam.sx(cc[0], cc[2]), sy = cam.sy(cc[1], cc[2]);
        if (sx < minX) minX = sx;
        if (sx > maxX) maxX = sx;
        if (sy < minY) minY = sy;
        if (sy > maxY) maxY = sy;
      }
      if (!anyFront) continue;
      if (anyBehind) {
        // Conservative: straddles the near plane.
        minX = -1e5;
        minY = -1e5;
        maxX = 1e5;
        maxY = 1e5;
      }
      if (maxX < 0 || minX > size.width || maxY < 0 || minY > size.height) continue;
      n.sx0 = minX;
      n.sy0 = minY;
      n.sx1 = maxX;
      n.sy1 = maxY;
      final cx = (n.x0 + n.x1) / 2, cy = (n.y0 + n.y1) / 2, cz = (n.z0 + n.z1) / 2;
      n.dist = math.sqrt((cx - ex) * (cx - ex) + (cy - ey) * (cy - ey) + (cz - ez) * (cz - ez));
      vis.add(n);
    }
    final count = vis.length;
    for (var i = 0; i < count; i++) {
      final a = vis[i];
      for (var j = i + 1; j < count; j++) {
        final b = vis[j];
        if (a.sx1 < b.sx0 || b.sx1 < a.sx0 || a.sy1 < b.sy0 || b.sy1 < a.sy0) continue;
        final r = _compare(a, b, ex, ey, ez);
        if (r > 0) {
          // a in front: draw b first.
          b.after.add(i);
          a.indeg++;
        } else if (r < 0) {
          a.after.add(j);
          b.indeg++;
        }
      }
    }
    // Kahn's algorithm, always emitting the farthest ready node first.
    final out = <_Node>[];
    final ready = <int>[for (var i = 0; i < count; i++) if (vis[i].indeg == 0) i];
    var remaining = count;
    while (remaining > 0) {
      int pick;
      if (ready.isEmpty) {
        // Cycle: break it at the farthest unfinished node.
        pick = -1;
        for (var i = 0; i < count; i++) {
          if (!vis[i].done && (pick < 0 || vis[i].dist > vis[pick].dist)) pick = i;
        }
      } else {
        var bi = 0;
        for (var k = 1; k < ready.length; k++) {
          if (vis[ready[k]].dist > vis[ready[bi]].dist) bi = k;
        }
        pick = ready.removeAt(bi);
      }
      final n = vis[pick];
      if (n.done) continue;
      n.done = true;
      remaining--;
      out.add(n);
      for (final m in n.after) {
        final t = vis[m];
        if (t.done) continue;
        t.indeg--;
        if (t.indeg == 0) ready.add(m);
      }
    }
    return out;
  }

  /// >0 when a must be drawn after b (a is in front), <0 for the opposite, 0 unknown.
  int _compare(_Node a, _Node b, double ex, double ey, double ez) {
    const eps = 0.01;
    // X
    if (a.x1 <= b.x0 + eps) {
      if (ex >= b.x0) return -1;
      if (ex <= a.x1) return 1;
      return 0;
    }
    if (b.x1 <= a.x0 + eps) {
      if (ex >= a.x0) return 1;
      if (ex <= b.x1) return -1;
      return 0;
    }
    // Y
    if (a.y1 <= b.y0 + eps) {
      if (ey >= b.y0) return -1;
      if (ey <= a.y1) return 1;
      return 0;
    }
    if (b.y1 <= a.y0 + eps) {
      if (ey >= a.y0) return 1;
      if (ey <= b.y1) return -1;
      return 0;
    }
    // Z
    if (a.z1 <= b.z0 + eps) {
      if (ez >= b.z0) return -1;
      if (ez <= a.z1) return 1;
      return 0;
    }
    if (b.z1 <= a.z0 + eps) {
      if (ez >= a.z0) return 1;
      if (ez <= b.z1) return -1;
      return 0;
    }
    // Overlapping volumes: the player wins, then decals go on top of what they sit on.
    if (a.kind == _K.avatar && b.kind != _K.avatar) return 1;
    if (b.kind == _K.avatar && a.kind != _K.avatar) return -1;
    if (a.overlay != b.overlay) return a.overlay ? 1 : -1;
    return 0;
  }

  // ------------------------------------------------------------ drawing
  void _drawNode(Canvas canvas, _Node n, GameWorld? w) {
    switch (n.kind) {
      case _K.solid:
        _drawSolid(n.ref as Solid);
      case _K.lava:
        final s = n.ref as Solid;
        final glow = 0.5 + 0.5 * math.sin(_time * 3 + s.center.x);
        final top = lerpArgb(0xFFFF5A1F, 0xFFFFB020, glow * 0.6);
        box(s.center.x, s.center.y, s.center.z, s.size.x / 2, s.size.y / 2, s.size.z / 2, 0xFFE0431A,
            top: top, glow: 0.25, pattern: options.hazardPatterns ? TopPattern.lava : TopPattern.none, outline: false);
      case _K.decor:
        _drawDecor(n.ref as Decor);
      case _K.spinner:
        final sp = n.ref as Spinner;
        final ang = sp.angle + n.sub * math.pi / 2;
        final rot = Mat3.rotY(ang);
        final col = sp.lethal ? 0xFF22F0FF : 0xFFFFD23F;
        box(sp.center.x, sp.center.y, sp.center.z, sp.width / 2, sp.height / 2, sp.length / 2, sp.lethal ? 0xFF1D6E8C : 0xFF2B2F3A,
            rot: rot,
            top: col,
            edge: sp.lethal ? 0xFF22F0FF : null,
            pattern: options.hazardPatterns && !sp.lethal ? TopPattern.hazard : TopPattern.none,
            glow: sp.lethal ? 0.3 + 0.2 * math.sin(_time * 20) : 0);
      case _K.pendulum:
        final p = n.ref as Pendulum;
        final rot = p.alongX ? Mat3.rotZ(p.angle) : Mat3.rotX(-p.angle);
        const mid = 0.5;
        final armC = p.alongX
            ? Vec3(p.pivot.x + p.length * mid * math.sin(p.angle), p.pivot.y - p.length * mid * math.cos(p.angle), p.pivot.z)
            : Vec3(p.pivot.x, p.pivot.y - p.length * mid * math.cos(p.angle), p.pivot.z + p.length * mid * math.sin(p.angle));
        box(armC.x, armC.y, armC.z, 0.09, p.length / 2, 0.09, 0xFF6B7280, rot: rot, outline: false);
        final h = p.headCenter;
        box(h.x, h.y, h.z, p.head.x / 2, p.head.y / 2, p.head.z / 2, p.lethal ? 0xFF7A1FA2 : 0xFFD7263D,
            rot: rot, top: 0xFFFFD23F, pattern: options.hazardPatterns ? TopPattern.hazard : TopPattern.none);
      case _K.laserPost:
        final l = n.ref as Laser;
        final b = l.box;
        final cx = (n.x0 + n.x1) / 2, cz = (n.z0 + n.z1) / 2;
        box(cx, b.cy, cz, 0.12, b.sy / 2 + 0.08, 0.12, 0xFF2B2F3A, top: l.on ? 0xFFFF2B4A : 0xFF6B7280, edge: l.on ? 0xFFFF2B4A : null);
        if (n.sub == 1) _laserBeam(canvas, l);
      case _K.coin:
        _coin(canvas, n.ref as Pickup);
      case _K.gem:
        _gem(canvas, n.ref as Pickup);
      case _K.cpPad:
        final c = n.ref as Checkpoint;
        box(c.pos.x, c.pos.y + 0.005, c.pos.z, 1.0, 0.02, 1.0, c.active ? 0xFF2ECC71 : 0xFF8A94A6,
            pattern: TopPattern.ring, param: c.active ? 1 : 0, outline: false);
      case _K.cpFlag:
        final c = n.ref as Checkpoint;
        final rot = Mat3.rotY(c.yaw);
        final rx = math.cos(c.yaw), rz = -math.sin(c.yaw);
        final px = c.pos.x - rx * 0.9, pz = c.pos.z - rz * 0.9;
        box(px, c.pos.y + 1.3, pz, 0.07, 1.3, 0.07, 0xFFE8ECF2, rot: rot, outline: false);
        final wave = math.sin(_time * 6) * 0.08;
        final raise = c.active ? math.min(1.0, (_time - c.activatedAt).abs() * 2) : 0.0;
        final fy = c.pos.y + 1.4 + 1.0 * (c.active ? raise : 0.0);
        final col = c.active ? 0xFF2ECC71 : 0xFFFF4757;
        box(px + rx * 0.5, fy, pz + rz * 0.5, 0.45, 0.28, 0.035, col, rot: rot * Mat3.rotY(wave), outline: false);
      case _K.finishPart:
        final f = n.ref as Finish;
        final cx = (n.x0 + n.x1) / 2, cy = (n.y0 + n.y1) / 2, cz = (n.z0 + n.z1) / 2;
        if (n.sub < 2) {
          box(cx, cy, cz, 0.3, 2.1, 0.3, 0xFFFFFFFF, top: 0xFFFFD23F, pattern: TopPattern.none);
        } else {
          final hx = (n.x1 - n.x0) / 2, hz = (n.z1 - n.z0) / 2;
          final pulse = 0.12 * math.sin(_time * 4);
          box(cx, cy, cz, hx, 0.4, hz, 0xFFFF4757, top: 0xFFFFD23F, glow: pulse, pattern: TopPattern.checker);
          // Checkered front band.
          final rx = math.cos(f.yaw).abs() > 0.5;
          for (var i = 0; i < 8; i++) {
            final t = -1 + (i + 0.5) / 4;
            final bx = rx ? cx + t * hx : cx, bz = rx ? cz : cz + t * hz;
            box(bx, cy, bz, rx ? hx / 8 : hz + 0.02, 0.25, rx ? hz + 0.02 : hz / 8, i.isEven ? 0xFF1B1E24 : 0xFFFFFFFF, outline: false);
          }
        }
      case _K.finishPad:
        final f = n.ref as Finish;
        final hw = f.width / 2 - 1.0;
        box(f.pos.x, f.pos.y + 0.005, f.pos.z, hw, 0.02, hw, 0xFFFFFFFF, pattern: TopPattern.checker, outline: false);
      case _K.avatar:
        _avatar(n.ref as List<AvatarPart>);
      case _K.shadow:
        final p = n.ref as Player;
        _shadow(canvas, p.pos.x, n.y0 + 0.012, p.pos.z, 0.45 * (1 - clampD((p.pos.y - n.y0) / 12, 0, 0.7)), 0.38);
      case _K.fallerShadow:
        final s = n.ref as Solid;
        final u = w == null ? 0.0 : s.fallerPhase(w.time);
        final k = clampD(u / 0.55, 0.25, 1);
        _shadow(canvas, s.center.x, n.y0 + 0.022, s.center.z, s.size.x / 2 * (0.5 + 0.5 * k), 0.25 + 0.35 * k, square: true);
    }
  }

  void _drawSolid(Solid s) {
    var cx = s.center.x, cy = s.center.y, cz = s.center.z;
    if (s.kind == BoxKind.collapse) {
      cy -= s.fallOffset;
      final sh = s.shake;
      if (sh > 0) {
        cx += math.sin(_time * 60) * 0.05 * (1 + sh * 2);
        cz += math.cos(_time * 53) * 0.05 * (1 + sh * 2);
      }
    }
    final hx = s.size.x / 2, hy = s.size.y / 2, hz = s.size.z / 2;
    final base = argb(s.color);
    final edge = s.edge == null ? null : argb(s.edge!);
    switch (s.kind) {
      case BoxKind.bounce:
        box(cx, cy, cz, hx, hy, hz, 0xFF1F9E4A, top: base, pattern: TopPattern.bounce, glow: 0.1 * math.sin(_time * 6));
      case BoxKind.boost:
        box(cx, cy, cz, hx, hy, hz, 0xFFB86E00, top: base, pattern: TopPattern.boost, param: math.atan2(s.dirX, s.dirZ));
      case BoxKind.collapse:
        box(cx, cy, cz, hx, hy, hz, shadeArgb(base, 0.85), top: base, edge: edge, pattern: TopPattern.crack);
      case BoxKind.ice:
        box(cx, cy, cz, hx, hy, hz, 0xFF8FD3F0, top: base, edge: edge, pattern: TopPattern.ice);
      default:
        if (s.faller) {
          final u = _time;
          box(cx, cy, cz, hx, hy, hz, base, edge: edge, top: 0xFFFFD23F, pattern: options.hazardPatterns ? TopPattern.hazard : TopPattern.none,
              glow: s.crushing ? 0.2 + 0.1 * math.sin(u * 30) : 0);
        } else {
          final sides = theme.floorKind == FloorKind.lava ? shadeArgb(base, 0.8) : base;
          box(cx, cy, cz, hx, hy, hz, sides, top: base, edge: edge, pattern: s.isMover ? TopPattern.grate : TopPattern.none);
        }
    }
  }

  void _drawDecor(Decor d) {
    final c = d.center;
    final hx = d.size.x / 2, hy = d.size.y / 2, hz = d.size.z / 2;
    final col = argb(d.color);
    switch (d.kind) {
      case 'cloud':
        box(c.x, c.y, c.z, hx, hy, hz, 0xFFF4F9FF, top: 0xFFFFFFFF, outline: false);
        box(c.x - hx * 0.35, c.y + hy * 1.1, c.z + hz * 0.1, hx * 0.45, hy * 0.7, hz * 0.6, 0xFFF4F9FF, top: 0xFFFFFFFF, outline: false);
        box(c.x + hx * 0.3, c.y + hy * 0.9, c.z - hz * 0.15, hx * 0.38, hy * 0.6, hz * 0.55, 0xFFF4F9FF, top: 0xFFFFFFFF, outline: false);
      case 'island':
        box(c.x, c.y, c.z, hx, hy, hz, 0xFF8B5E34, top: col);
        box(c.x, c.y - hy * 1.6, c.z, hx * 0.6, hy * 0.7, hz * 0.6, 0xFF6E4A2A, outline: false);
        box(c.x + hx * 0.3, c.y + hy + 0.8, c.z, 0.25, 0.8, 0.25, 0xFF8B5E34, outline: false);
        box(c.x + hx * 0.3, c.y + hy + 2.2, c.z, 1.0, 0.7, 1.0, 0xFF3BA552, top: 0xFF58D26B, outline: false);
      case 'vent':
        box(c.x, c.y, c.z, hx, hy, hz, col, top: 0xFFFF7A1F, glow: 0.2 + 0.15 * math.sin(_time * 2 + c.x));
      case 'neon':
        box(c.x, c.y, c.z, hx, hy, hz, col, edge: d.edge == null ? null : argb(d.edge!), outline: false);
      default:
        box(c.x, c.y, c.z, hx, hy, hz, col, edge: d.edge == null ? null : argb(d.edge!));
    }
  }

  void _avatar(List<AvatarPart> parts) {
    final ex = cam.eye.x, ey = cam.eye.y, ez = cam.eye.z;
    final sorted = List<AvatarPart>.of(parts)
      ..sort((a, b) {
        final da = (a.c.x - ex) * (a.c.x - ex) + (a.c.y - ey) * (a.c.y - ey) + (a.c.z - ez) * (a.c.z - ez);
        final db = (b.c.x - ex) * (b.c.x - ex) + (b.c.y - ey) * (b.c.y - ey) + (b.c.z - ez) * (b.c.z - ez);
        return db.compareTo(da);
      });
    for (final p in sorted) {
      box(p.c.x, p.c.y, p.c.z, p.hx, p.hy, p.hz, p.color, rot: p.rot, top: p.top, outline: false);
    }
  }

  void _shadow(Canvas canvas, double x, double y, double z, double r, double alpha, {bool square = false}) {
    batch.flush(canvas);
    final pts = <Offset>[];
    const seg = 14;
    for (var i = 0; i < (square ? 4 : seg); i++) {
      double px, pz;
      if (square) {
        px = x + (i == 0 || i == 3 ? -r : r);
        pz = z + (i < 2 ? -r : r);
      } else {
        final a = i / seg * math.pi * 2;
        px = x + math.cos(a) * r;
        pz = z + math.sin(a) * r;
      }
      final p = cam.project(px, y, pz);
      if (p == null) return;
      pts.add(p);
    }
    _fx
      ..shader = null
      ..color = Color.fromARGB((alpha * 255).round(), 0, 0, 0);
    canvas.drawPath(Path()..addPolygon(pts, true), _fx);
  }

  void _laserBeam(Canvas canvas, Laser l) {
    if (!l.on && !l.warning) return;
    final b = l.box;
    final alongX = b.sx > b.sz;
    final y0 = b.minY, y1 = b.maxY;
    final a = alongX ? cam.project(b.minX, y0, b.cz) : cam.project(b.cx, y0, b.minZ);
    final bb = alongX ? cam.project(b.maxX, y0, b.cz) : cam.project(b.cx, y0, b.maxZ);
    final c = alongX ? cam.project(b.maxX, y1, b.cz) : cam.project(b.cx, y1, b.maxZ);
    final d = alongX ? cam.project(b.minX, y1, b.cz) : cam.project(b.cx, y1, b.minZ);
    if (a == null || bb == null || c == null || d == null) return;
    batch.flush(canvas);
    final flicker = l.on ? 0.85 + 0.15 * math.sin(_time * 40) : (math.sin(_time * 50) > 0 ? 0.3 : 0.05);
    _fx
      ..shader = null
      ..color = Color.fromARGB((110 * flicker).round(), 255, 30, 70);
    canvas.drawPath(Path()..addPolygon([a, bb, c, d], true), _fx);
    if (l.on) {
      // Bright scan lines across the gate (pattern cue, not just colour).
      final lines = l.alwaysOn ? 1 : 5;
      _fx.color = const Color(0xF0FFE6EE);
      for (var i = 0; i < lines; i++) {
        final t = lines == 1 ? 0.5 : (i + 0.5) / lines;
        final p0 = Offset.lerp(a, d, t)!, p1 = Offset.lerp(bb, c, t)!;
        canvas.drawLine(p0, p1, _fx..strokeWidth = 2.2);
      }
    }
  }

  void _coin(Canvas canvas, Pickup c) {
    final bob = math.sin(_time * 3 + c.pos.x) * 0.12;
    final dx = c.pos.x - cam.eye.x, dy = c.pos.y + bob - cam.eye.y, dz = c.pos.z - cam.eye.z;
    final zc = dx * cam.fx + dy * cam.fy + dz * cam.fz;
    if (zc < cam.near + 0.3) return;
    final dist = math.sqrt(dx * dx + dy * dy + dz * dz);
    final p = cam.project(c.pos.x, c.pos.y + bob, c.pos.z)!;
    final r = cam.focal * 0.34 / zc;
    if (r < 0.6) return;
    batch.flush(canvas);
    final spin = math.cos(_time * 4 + c.pos.z * 0.7);
    final w = math.max(0.18, spin.abs()) * r;
    final fog = _fogAt(dist);
    _fx.shader = null;
    _fx.color = Color(lerpArgb(0xFFB8860B, fogInt, fog));
    canvas.drawOval(Rect.fromCenter(center: p, width: w * 2, height: r * 2), _fx);
    _fx.color = Color(lerpArgb(0xFFFFD23F, fogInt, fog));
    canvas.drawOval(Rect.fromCenter(center: p, width: w * 1.6, height: r * 1.65), _fx);
    if (r > 4 && spin.abs() > 0.4) {
      _fx.color = Color(lerpArgb(0xFFFFF4B0, fogInt, fog));
      canvas.drawOval(Rect.fromCenter(center: p.translate(-w * 0.2, -r * 0.25), width: w * 0.5, height: r * 0.5), _fx);
    }
  }

  void _gem(Canvas canvas, Pickup g) {
    final bob = math.sin(_time * 2.2) * 0.2;
    final p = cam.project(g.pos.x, g.pos.y + bob, g.pos.z);
    if (p == null) return;
    final zc = cam.camZ(g.pos.x, g.pos.y, g.pos.z);
    final r = cam.focal * 0.5 / zc;
    if (r < 1) return;
    batch.flush(canvas);
    final s = math.cos(_time * 2.5);
    final w = math.max(0.3, s.abs()) * r * 0.8;
    _fx.shader = Gradient.radial(p, r * 2.2, [const Color(0x66E0B0FF), const Color(0x00E0B0FF)]);
    canvas.drawCircle(p, r * 2.2, _fx);
    _fx.shader = null;
    final top = p.translate(0, -r * 1.1), bottom = p.translate(0, r * 1.1);
    final left = p.translate(-w, -r * 0.2), right = p.translate(w, -r * 0.2);
    _fx.color = const Color(0xFF8B3DFF);
    canvas.drawPath(Path()..addPolygon([top, right, bottom, left], true), _fx);
    _fx.color = const Color(0xFFD9B8FF);
    canvas.drawPath(Path()..addPolygon([top, right, p.translate(0, -r * 0.2)], true), _fx);
    _fx.color = const Color(0xFF22F0FF);
    canvas.drawPath(Path()..addPolygon([left, p.translate(0, -r * 0.2), bottom], true), _fx);
  }

  void _particles(Canvas canvas, ParticleSystem ps) {
    _fx.shader = null;
    for (final p in ps.items) {
      final s = cam.project(p.x, p.y, p.z);
      if (s == null) continue;
      final zc = cam.camZ(p.x, p.y, p.z);
      final r = cam.focal * p.size / zc * (1 - p.t * 0.5);
      if (r < 0.4) continue;
      final a = math.max(0, math.min(255, ((1 - p.t) * ((p.color >> 24) & 0xFF)).round()));
      _fx.color = Color(withAlpha(p.color, a));
      canvas.drawCircle(s, r, _fx);
    }
  }

  /// World-space height above which the player box is drawn (debug helper).
  static double playerTop(Vec3 feet) => feet.y + PhysicsConfig.height;
}
