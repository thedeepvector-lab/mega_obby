import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../game/engine/avatar_model.dart';
import '../game/engine/level_data.dart';
import '../game/engine/world.dart';
import '../game/engine/world_theme.dart';
import '../game/math/vec.dart';
import '../game/render/camera.dart';
import '../game/render/particles.dart';
import '../game/render/scene_renderer.dart';

/// Small handcrafted diorama used behind menus (home hero, avatar preview…).
LevelData showcaseLevel(String theme) {
  final plat = switch (theme) { 'lava' => '#7C6F86', 'neon' => '#25295A', _ => '#58D26B' };
  final edge = theme == 'neon' ? '#22F0FF' : null;
  final ents = <Map<String, dynamic>>[
    {'t': 'box', 'k': 'solid', 'p': [0, -0.6, 0], 's': [5.5, 1.2, 5.5], 'c': plat, if (edge != null) 'e': edge},
    {'t': 'box', 'k': 'solid', 'p': [0, -1.9, 0], 's': [3.6, 1.4, 3.6], 'c': theme == 'sky' ? '#8B5E34' : '#3A2F38'},
    {'t': 'box', 'k': 'solid', 'p': [5.2, 0.2, 3.5], 's': [2.2, 0.6, 2.2], 'c': theme == 'sky' ? '#FFD23F' : '#9AA5B1', if (edge != null) 'e': '#FF2BD6'},
    {'t': 'box', 'k': 'solid', 'p': [-5.0, 0.9, 4.5], 's': [2.0, 0.6, 2.0], 'c': theme == 'sky' ? '#FF7AB6' : '#8E7A6B', if (edge != null) 'e': '#A6FF3B'},
    {'t': 'box', 'k': 'solid', 'p': [-2.0, 1.8, 9.0], 's': [2.4, 0.6, 2.4], 'c': theme == 'sky' ? '#4FA3FF' : '#6C7A89', if (edge != null) 'e': '#FFE53B'},
    {'t': 'box', 'k': 'bounce', 'p': [1.6, 0.1, 1.6], 's': [1.2, 0.2, 1.2], 'c': '#3CF06E'},
    {'t': 'coin', 'p': [5.2, 1.5, 3.5]},
    {'t': 'coin', 'p': [-5.0, 2.2, 4.5]},
    {'t': 'coin', 'p': [-2.0, 3.1, 9.0]},
    {'t': 'coin', 'p': [2.6, 1.2, 5.6]},
    {'t': 'decor', 'k': theme == 'sky' ? 'cloud' : (theme == 'lava' ? 'vent' : 'neon'), 'p': [10, -3, 16], 's': [9, 2.4, 6], 'c': theme == 'sky' ? '#FFFFFF' : '#2E2630', if (edge != null) 'e': '#FF2BD6'},
    {'t': 'decor', 'k': theme == 'sky' ? 'cloud' : 'rock', 'p': [-14, 2, 18], 's': [10, 2.0, 7], 'c': theme == 'sky' ? '#FFFFFF' : '#3A2F38'},
    {'t': 'decor', 'k': theme == 'sky' ? 'island' : 'rock', 'p': [-9, -6, -4], 's': [6, 2.4, 6], 'c': theme == 'sky' ? '#58D26B' : '#4A3A3F'},
    {'t': 'decor', 'k': theme == 'sky' ? 'tower' : 'neon', 'p': [16, -8, 30], 's': [5, 26, 5], 'c': theme == 'sky' ? '#9FD3FF' : '#141634', if (edge != null) 'e': '#22F0FF'},
  ];
  return LevelData.fromJson({
    'id': 'showcase',
    'world': 0,
    'index': 0,
    'number': 0,
    'name': 'Showcase',
    'theme': theme,
    'difficulty': 1,
    'boss': false,
    'doubleJump': false,
    'expected': 0,
    'gold': 0,
    'silver': 0,
    'coins': 0,
    'checkpoints': 0,
    'killY': -30,
    'spawn': {
      'p': [0, 0, 0],
      'yaw': 0
    },
    'entities': ents,
  });
}

/// Live 3D view of the player's avatar, optionally standing on a diorama.
class AvatarScene extends StatefulWidget {
  final AvatarLook look;
  final AvatarPose pose;
  final bool stage;
  final String theme;
  final bool autoRotate;
  final bool interactive;
  final double distance;
  final double pitch;
  final double targetY;
  final double baseYaw;

  const AvatarScene({
    super.key,
    required this.look,
    this.pose = AvatarPose.idle,
    this.stage = true,
    this.theme = 'sky',
    this.autoRotate = true,
    this.interactive = true,
    this.distance = 5.2,
    this.pitch = 0.2,
    this.targetY = 1.05,
    this.baseYaw = math.pi + 0.45,
  });

  @override
  State<AvatarScene> createState() => _AvatarSceneState();
}

class _AvatarSceneState extends State<AvatarScene> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  double _yaw = 0;
  double _spin = 0;
  double _idleAfterDrag = 0;
  GameWorld? _world;
  final ParticleSystem _particles = ParticleSystem(capacity: 60);
  double _sparkle = 0;

  @override
  void initState() {
    super.initState();
    _yaw = widget.baseYaw;
    if (widget.stage) _world = GameWorld(showcaseLevel(widget.theme));
    Duration last = Duration.zero;
    _ticker = createTicker((d) {
      final dt = ((d - last).inMicroseconds / 1e6).clamp(0.0, 0.05).toDouble();
      last = d;
      _time.value += dt;
      if (widget.autoRotate && _idleAfterDrag <= 0) {
        _spin += dt * 0.35;
      }
      if (_idleAfterDrag > 0) _idleAfterDrag -= dt;
      _particles.update(dt);
      final trail = widget.look.trail;
      if (trail != 'trail_none') {
        _sparkle += dt;
        if (_sparkle > 0.12) {
          _sparkle = 0;
          final colors = _trailColors(trail);
          final a = _particles.rand(0, math.pi * 2);
          _particles.add(Particle(math.cos(a) * 0.5, 0.2, math.sin(a) * 0.5, 0, _particles.rand(0.6, 1.4), 0, 1.0, 0.08,
              colors[(_time.value * 7).floor() % colors.length]));
        }
      }
    })
      ..start();
  }

  List<int> _trailColors(String id) => switch (id) {
        'trail_sparkle' => const [0xFFFFE27A, 0xFFFFFFFF],
        'trail_bubbles' => const [0xCC8FD3FF, 0xCCFFFFFF],
        'trail_fire' => const [0xFFFF5A1F, 0xFFFFB020],
        'trail_neon' => const [0xFF22F0FF, 0xFFFF2BD6],
        'trail_rainbow' => const [0xFFFF4757, 0xFFFFD23F, 0xFF58D26B, 0xFF4FA3FF, 0xFFB07CFF],
        _ => const [0xFFFFFFFF],
      };

  @override
  void didUpdateWidget(covariant AvatarScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme != widget.theme && widget.stage) _world = GameWorld(showcaseLevel(widget.theme));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      painter: _AvatarPainter(this),
      size: Size.infinite,
    );
    if (!widget.interactive) return paint;
    return GestureDetector(
      onHorizontalDragUpdate: (d) {
        _yaw -= d.delta.dx * 0.012;
        _idleAfterDrag = 2.5;
      },
      child: paint,
    );
  }
}

class _AvatarPainter extends CustomPainter {
  final _AvatarSceneState s;
  final Camera3D cam = Camera3D();
  late final SceneRenderer renderer;

  _AvatarPainter(this.s) : super(repaint: s._time) {
    renderer = SceneRenderer(cam, WorldTheme.byId(s.widget.theme), options: const RenderOptions(highQuality: true, drawDistance: 90));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget;
    final t = s._time.value;
    renderer.theme = WorldTheme.byId(w.theme);
    cam.yaw = s._yaw + s._spin;
    cam.pitch = w.pitch;
    cam.distance = w.distance;
    cam.fovY = 0.8;
    cam.target.set(0, w.targetY, 0);
    final parts = buildAvatar(
      look: w.look,
      feet: Vec3(0, 0, 0),
      facing: 0,
      pose: w.pose,
      time: t,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    renderer.render(
      canvas,
      size,
      world: s._world,
      avatar: parts,
      particles: s._particles,
      time: t,
      drawBackground: w.stage,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AvatarPainter oldDelegate) => true;
}
