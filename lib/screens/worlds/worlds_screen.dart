import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../game/engine/level_data.dart';
import '../../services/level_repository.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import 'level_details_sheet.dart';

Color worldColor(String theme) => switch (theme) { 'lava' => const Color(0xFFE2542A), 'neon' => const Color(0xFF6C2BD9), _ => T.sky };
Color worldBg(String theme) => switch (theme) { 'lava' => const Color(0xFF3A1B22), 'neon' => const Color(0xFF15123A), _ => T.bg };

/// World selection + island level map (one island per level).
class WorldsScreen extends StatefulWidget {
  final int? focusWorld;
  const WorldsScreen({super.key, this.focusWorld});
  @override
  State<WorldsScreen> createState() => _WorldsScreenState();
}

class _WorldsScreenState extends State<WorldsScreen> {
  int _world = 1;

  @override
  void initState() {
    super.initState();
    _world = widget.focusWorld ?? _defaultWorld();
  }

  int _defaultWorld() {
    final app = context.read<AppState>();
    return app.nextUp?.world ?? 1;
  }

  @override
  void didUpdateWidget(covariant WorldsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusWorld != null && widget.focusWorld != oldWidget.focusWorld) _world = widget.focusWorld!;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final info = LevelRepository.worlds[_world - 1];
    final unlocked = app.isWorldUnlocked(_world);
    final levels = app.repo.inWorld(_world);
    final stars = app.data.starsInWorld(_world);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      color: worldBg(info.theme),
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: Row(children: [
              Text('WORLDS', style: T.h1().copyWith(shadows: T.textOutline)),
              const Spacer(),
              CoinPill(coins: app.coins),
            ]),
          ),
          // World tabs
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Row(children: [
              for (final w in LevelRepository.worlds)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: GestureDetector(
                      onTap: () => setState(() => _world = w.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: w.id == _world ? worldColor(w.theme) : Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withOpacity(w.id == _world ? 0.9 : 0.25), width: 2),
                        ),
                        child: Column(children: [
                          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            if (!app.isWorldUnlocked(w.id)) const Icon(Icons.lock_rounded, color: Colors.white, size: 15),
                            Text(' WORLD ${w.id}', style: T.num(Colors.white, 14)),
                          ]),
                          Text(w.name, style: T.bodyStyle(Colors.white, 11.5, FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          // World header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Panel(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(info.name, style: T.h2())),
                      const SizedBox(width: 8),
                      Tag(info.difficulty, color: worldColor(info.theme).withOpacity(0.14), textColor: worldColor(info.theme)),
                    ]),
                    const SizedBox(height: 4),
                    Text(info.tagline, style: T.bodyStyle(T.ink2, 13.5)),
                    if (!unlocked) ...[
                      const SizedBox(height: 8),
                      Row(children: [
                        const Icon(Icons.lock_rounded, size: 18, color: T.red),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Beat the World ${_world - 1} boss and earn ${app.worldStarRequirement(_world)}★ in ${LevelRepository.worlds[_world - 2].name} '
                            '(${app.data.starsInWorld(_world - 1)}/${app.worldStarRequirement(_world)}).',
                            style: T.bodyStyle(T.red, 13, FontWeight.w700),
                          ),
                        ),
                      ]),
                    ],
                  ]),
                ),
                const SizedBox(width: 10),
                Column(children: [
                  const Icon(Icons.star_rounded, color: T.gold, size: 34),
                  Text('$stars/30', style: T.num(T.ink, 18)),
                ]),
              ]),
            ),
          ),
          Expanded(
            child: levels.isEmpty
                ? Center(child: Text('No levels found', style: T.h3(Colors.white)))
                : _IslandMap(levels: levels, theme: info.theme, worldUnlocked: unlocked),
          ),
        ]),
      ),
    );
  }
}

class _IslandMap extends StatelessWidget {
  final List<LevelMeta> levels;
  final String theme;
  final bool worldUnlocked;
  const _IslandMap({required this.levels, required this.theme, required this.worldUnlocked});

  static const _xs = [0.28, 0.72, 0.36, 0.7, 0.26, 0.64, 0.3, 0.74, 0.38, 0.5];
  static const _rowH = 150.0;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final total = levels.length * _rowH + 60;
      final points = [
        for (var i = 0; i < levels.length; i++) Offset(w * _xs[i % _xs.length], 70 + i * _rowH),
      ];
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 30),
        child: SizedBox(
          height: total,
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _PathPainter(points))),
            for (var i = 0; i < levels.length; i++)
              Positioned(
                left: points[i].dx - 70,
                top: points[i].dy - 62,
                width: 140,
                height: 136,
                child: _IslandNode(
                  meta: levels[i],
                  theme: theme,
                  unlocked: app.isLevelUnlocked(levels[i]),
                  stars: app.data.recordOrNull(levels[i].id)?.stars ?? 0,
                  completed: app.data.recordOrNull(levels[i].id)?.completed ?? false,
                  isNext: app.nextUp?.id == levels[i].id,
                ),
              ),
          ]),
        ),
      );
    });
  }
}

class _PathPainter extends CustomPainter {
  final List<Offset> pts;
  _PathPainter(this.pts);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withOpacity(0.55)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i] + const Offset(0, 30), b = pts[i + 1] + const Offset(0, -10);
      final d = (b - a).distance;
      final n = (d / 16).floor();
      for (var k = 0; k < n; k += 2) {
        final t0 = k / n, t1 = math.min(1.0, (k + 1) / n);
        canvas.drawLine(Offset.lerp(a, b, t0)!, Offset.lerp(a, b, t1)!, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PathPainter oldDelegate) =>
      oldDelegate.pts.length != pts.length || (pts.isNotEmpty && oldDelegate.pts.first != pts.first);
}

class _IslandNode extends StatelessWidget {
  final LevelMeta meta;
  final String theme;
  final bool unlocked;
  final int stars;
  final bool completed;
  final bool isNext;
  const _IslandNode({required this.meta, required this.theme, required this.unlocked, required this.stars, required this.completed, required this.isNext});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${meta.id} ${meta.name}${unlocked ? '' : ', locked'}, $stars stars',
      child: GestureDetector(
        onTap: () => showLevelDetails(context, meta),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          Positioned.fill(
            child: CustomPaint(painter: IslandPainter(theme: theme, seed: meta.number, boss: meta.boss, dim: !unlocked)),
          ),
          if (completed)
            Positioned(top: 0, child: StarRow(stars: stars, size: 24)),
          Positioned(
            bottom: 2,
            child: _LevelBadge(meta: meta, unlocked: unlocked, highlight: isNext),
          ),
          if (meta.boss)
            Positioned(
              top: completed ? 22 : 4,
              child: const Tag('BOSS', color: T.red, textColor: Colors.white, icon: Icons.whatshot_rounded),
            ),
        ]),
      ),
    );
  }
}

class _LevelBadge extends StatelessWidget {
  final LevelMeta meta;
  final bool unlocked;
  final bool highlight;
  const _LevelBadge({required this.meta, required this.unlocked, required this.highlight});

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: 62,
      height: 56,
      decoration: BoxDecoration(
        color: unlocked ? T.sky : const Color(0xFF7D8BA6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 4))],
      ),
      alignment: Alignment.center,
      child: unlocked
          ? Text(meta.id, style: T.num(Colors.white, 21).copyWith(shadows: T.textOutline))
          : const Icon(Icons.lock_rounded, color: Colors.white, size: 28),
    );
    if (!highlight) return box;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      builder: (_, v, child) => Transform.scale(scale: 1 + 0.08 * math.sin(v * math.pi), child: child),
      child: box,
    );
  }
}

/// Floating island illustration (top in the world's colour, rocky underside).
class IslandPainter extends CustomPainter {
  final String theme;
  final int seed;
  final bool boss;
  final bool dim;
  IslandPainter({required this.theme, required this.seed, this.boss = false, this.dim = false});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed * 31 + 7);
    final w = size.width, h = size.height;
    final cx = w / 2;
    final topY = h * 0.42;
    final rw = w * (boss ? 0.48 : 0.42);
    Color top, side, rock;
    switch (theme) {
      case 'lava':
        top = const Color(0xFF8E7A6B);
        side = const Color(0xFF5A4652);
        rock = const Color(0xFF3A2F38);
      case 'neon':
        top = const Color(0xFF2D2156);
        side = const Color(0xFF1E1846);
        rock = const Color(0xFF120F2E);
      default:
        top = const Color(0xFF58D26B);
        side = const Color(0xFF8B5E34);
        rock = const Color(0xFF6E4A2A);
    }
    if (dim) {
      top = Color.lerp(top, const Color(0xFF9AA5B8), 0.55)!;
      side = Color.lerp(side, const Color(0xFF7D8BA6), 0.55)!;
      rock = Color.lerp(rock, const Color(0xFF6B7891), 0.55)!;
    }
    // Underside rock (inverted jagged cone)
    final under = Path()..moveTo(cx - rw, topY + 6);
    const steps = 7;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = cx - rw + t * rw * 2;
      final depth = (1 - (2 * t - 1).abs()) * h * 0.42 + rng.nextDouble() * 8;
      under.lineTo(x, topY + 6 + depth * (i.isEven ? 1 : 0.8));
    }
    under.lineTo(cx + rw, topY + 6);
    under.close();
    canvas.drawPath(under, Paint()..color = rock);
    // Side band
    final sideRect = RRect.fromRectAndRadius(Rect.fromLTRB(cx - rw, topY - 4, cx + rw, topY + 14), const Radius.circular(10));
    canvas.drawRRect(sideRect, Paint()..color = side);
    // Top surface
    final topRect = RRect.fromRectAndRadius(Rect.fromLTRB(cx - rw, topY - 16, cx + rw, topY + 4), const Radius.circular(14));
    canvas.drawRRect(topRect, Paint()..color = top);
    // Theme props
    final propPaint = Paint();
    switch (theme) {
      case 'lava':
        propPaint.color = dim ? const Color(0xFFB0A0A0) : const Color(0xFFFF7A1F);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + rw * 0.25, topY - 8), width: rw * 0.7, height: 9), propPaint);
        propPaint.color = side;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - rw * 0.7, topY - 34, 14, 22), const Radius.circular(3)), propPaint);
      case 'neon':
        propPaint
          ..color = dim ? const Color(0xFF9AA5B8) : (seed.isEven ? const Color(0xFF22F0FF) : const Color(0xFFFF2BD6))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5;
        canvas.drawRRect(topRect, propPaint);
        canvas.drawRect(Rect.fromLTWH(cx - rw * 0.6, topY - 44, 12, 28), propPaint);
      default:
        // Little blocky tree
        propPaint.color = const Color(0xFF8B5E34);
        canvas.drawRect(Rect.fromLTWH(cx - rw * 0.62, topY - 34, 7, 20), propPaint);
        propPaint.color = dim ? const Color(0xFFAFC7B3) : const Color(0xFF3BA552);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - rw * 0.62 - 12, topY - 54, 31, 24), const Radius.circular(6)), propPaint);
    }
  }

  @override
  bool shouldRepaint(covariant IslandPainter oldDelegate) => oldDelegate.dim != dim || oldDelegate.theme != theme || oldDelegate.seed != seed;
}
