import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// ARGB int of a [Color] (kept in one place so SDK colour API changes are isolated).
// ignore: deprecated_member_use
int argb(Color c) => c.value;

int lerpArgb(int a, int b, double t) {
  if (t <= 0) return a;
  if (t >= 1) return b;
  final aa = (a >> 24) & 0xFF, ar = (a >> 16) & 0xFF, ag = (a >> 8) & 0xFF, ab = a & 0xFF;
  final ba = (b >> 24) & 0xFF, br = (b >> 16) & 0xFF, bg = (b >> 8) & 0xFF, bb = b & 0xFF;
  final na = (aa + (ba - aa) * t).round();
  final nr = (ar + (br - ar) * t).round();
  final ng = (ag + (bg - ag) * t).round();
  final nb = (ab + (bb - ab) * t).round();
  return (na << 24) | (nr << 16) | (ng << 8) | nb;
}

/// Multiplies RGB by [k] (lighting), keeping alpha.
int shadeArgb(int c, double k) {
  final a = (c >> 24) & 0xFF;
  var r = ((c >> 16) & 0xFF) * k;
  var g = ((c >> 8) & 0xFF) * k;
  var b = (c & 0xFF) * k;
  if (r > 255) r = 255;
  if (g > 255) g = 255;
  if (b > 255) b = 255;
  return (a << 24) | (r.round() << 16) | (g.round() << 8) | b.round();
}

int withAlpha(int c, int a) => (c & 0x00FFFFFF) | ((a & 0xFF) << 24);

Color colorOf(int c) => Color(c);

/// Accumulates coloured triangles and draws them with a single
/// `drawVertices` call. Triangles are drawn in insertion order, which is what
/// the painter's-algorithm renderer relies on.
class TriBatch {
  Float32List _pos = Float32List(6 * 2048);
  Int32List _col = Int32List(3 * 2048);
  int _n = 0; // vertex count
  final Paint _paint = Paint();
  int drawCalls = 0;
  int triangles = 0;

  void _grow() {
    final np = Float32List(_pos.length * 2)..setRange(0, _pos.length, _pos);
    final nc = Int32List(_col.length * 2)..setRange(0, _col.length, _col);
    _pos = np;
    _col = nc;
  }

  void tri(double x0, double y0, double x1, double y1, double x2, double y2, int c0, [int? c1, int? c2]) {
    if ((_n + 3) * 2 > _pos.length) _grow();
    final p = _n * 2;
    _pos[p] = x0;
    _pos[p + 1] = y0;
    _pos[p + 2] = x1;
    _pos[p + 3] = y1;
    _pos[p + 4] = x2;
    _pos[p + 5] = y2;
    _col[_n] = c0;
    _col[_n + 1] = c1 ?? c0;
    _col[_n + 2] = c2 ?? c0;
    _n += 3;
    triangles++;
  }

  void quad(double x0, double y0, double x1, double y1, double x2, double y2, double x3, double y3, int c) {
    tri(x0, y0, x1, y1, x2, y2, c);
    tri(x0, y0, x2, y2, x3, y3, c);
  }

  /// Convex polygon as a fan. [xy] holds n points (x, y interleaved).
  void poly(List<double> xy, int n, int c) {
    for (var i = 1; i < n - 1; i++) {
      tri(xy[0], xy[1], xy[i * 2], xy[i * 2 + 1], xy[i * 2 + 2], xy[i * 2 + 3], c);
    }
  }

  /// Thick screen-space line as a quad.
  void line(double x0, double y0, double x1, double y1, double w, int c) {
    var dx = x1 - x0, dy = y1 - y0;
    final l = (dx * dx + dy * dy);
    if (l < 1e-6) return;
    final inv = 1 / math.sqrt(l);
    dx *= inv;
    dy *= inv;
    final nx = -dy * w / 2, ny = dx * w / 2;
    quad(x0 + nx, y0 + ny, x1 + nx, y1 + ny, x1 - nx, y1 - ny, x0 - nx, y0 - ny, c);
  }

  bool get isEmpty => _n == 0;

  void flush(Canvas canvas) {
    if (_n == 0) return;
    final v = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_pos, 0, _n * 2),
      colors: Int32List.sublistView(_col, 0, _n),
    );
    canvas.drawVertices(v, BlendMode.dst, _paint);
    v.dispose();
    drawCalls++;
    _n = 0;
  }

  void resetStats() {
    drawCalls = 0;
    triangles = 0;
  }
}
