import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import 'home/home_shell.dart';
import 'onboarding_screen.dart';

const appVersion = '1.0.0';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  double _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    setState(() => _error = null);
    final app = context.read<AppState>();
    final started = DateTime.now();
    await app.init(onProgress: (p) {
      if (mounted) setState(() => _progress = p);
    });
    if (!mounted) return;
    if (app.loadError != null) {
      setState(() => _error = app.loadError);
      return;
    }
    app.audio.playMusic('music_menu');
    // Let the logo animation finish.
    final wait = const Duration(milliseconds: 1700) - DateTime.now().difference(started);
    if (wait > Duration.zero) await Future.delayed(wait);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, __, ___) => app.data.onboardingDone ? const HomeShell() : const OnboardingScreen(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.bgDeep,
      body: Stack(children: [
        const Positioned.fill(child: BlockSky()),
        SafeArea(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedBuilder(
                animation: _c,
                builder: (_, __) => GameLogo(t: _c.value, size: 1.0),
              ),
              const SizedBox(height: 40),
              if (_error == null)
                SizedBox(
                  width: 220,
                  child: Column(children: [
                    FatBar(value: _progress, color: T.yellow, track: Colors.white.withOpacity(0.35), height: 14),
                    const SizedBox(height: 10),
                    Text('LOADING…', style: T.num(Colors.white, 16).copyWith(shadows: T.textOutline)),
                  ]),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Panel(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('Something went wrong', style: T.h3()),
                      const SizedBox(height: 6),
                      Text(_error!, textAlign: TextAlign.center, style: T.bodyStyle(T.ink2, 13)),
                      const SizedBox(height: 12),
                      ArcadeButton(label: 'TRY AGAIN', icon: Icons.refresh_rounded, onTap: _boot, height: 48, fontSize: 18),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
        Positioned(
          bottom: 18,
          left: 0,
          right: 0,
          child: SafeArea(
            top: false,
            child: Text('v$appVersion · offline play, no account needed', textAlign: TextAlign.center, style: T.bodyStyle(Colors.white70, 12.5)),
          ),
        ),
      ]),
    );
  }
}

/// Solid-colour sky with drifting blocky clouds (menu background).
class BlockSky extends StatefulWidget {
  final Color color;
  const BlockSky({super.key, this.color = T.bgDeep});
  @override
  State<BlockSky> createState() => _BlockSkyState();
}

class _BlockSkyState extends State<BlockSky> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: _CloudPainter(_c, widget.color), size: Size.infinite),
      );
}

class _CloudPainter extends CustomPainter {
  final Animation<double> a;
  final Color color;
  _CloudPainter(this.a, this.color) : super(repaint: a);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final p = Paint()..color = Colors.white.withOpacity(0.16);
    final rng = math.Random(3);
    for (var i = 0; i < 9; i++) {
      final speed = 0.4 + rng.nextDouble() * 0.8;
      final w = 90 + rng.nextDouble() * 140;
      final y = rng.nextDouble() * size.height;
      final x = ((rng.nextDouble() + a.value * speed) % 1.0) * (size.width + w * 2) - w;
      final h = w * 0.28;
      final r = Radius.circular(h * 0.3);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), r), p);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + w * 0.2, y - h * 0.6, w * 0.45, h * 0.8), r), p);
    }
  }

  @override
  bool shouldRepaint(covariant _CloudPainter oldDelegate) => false;
}
