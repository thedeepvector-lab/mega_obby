import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../game/engine/level_data.dart';
import '../../game/render/scene_renderer.dart';
import '../../game/session/game_session.dart';
import '../../services/audio_service.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import 'controls.dart';
import 'game_overlays.dart';

/// Landscape gameplay screen: 3D view, HUD, touch controls and overlays.
class GameScreen extends StatefulWidget {
  final LevelMeta meta;
  const GameScreen({super.key, required this.meta});

  static Route<void> route(LevelMeta meta) => PageRouteBuilder(
        pageBuilder: (_, __, ___) => GameScreen(meta: meta),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      );

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late GameSession session;
  late final AppState _app;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _frameBudget = 0;
  bool _showResults = false;
  bool _replacing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _app = context.read<AppState>();
    session = GameSession(meta: widget.meta, app: _app)..addListener(_onSession);
    session.load();
    _ticker = createTicker(_onTick)..start();
  }

  void _onSession() {
    if (!mounted) return;
    if (session.state == SessionState.completed && !_showResults) {
      Future.delayed(const Duration(milliseconds: 1900), () {
        if (mounted && session.state == SessionState.completed) {
          AudioService.instance.play(Sfx.medal);
          setState(() => _showResults = true);
        }
      });
    }
    setState(() {});
  }

  void _onTick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0) return;
    final smooth = _app.settings.smooth60;
    if (!smooth) {
      // Battery saver: simulate every frame but render at ~30 fps.
      _frameBudget += dt;
      if (_frameBudget < 1 / 31) {
        session.tick(dt);
        return;
      }
      _frameBudget = 0;
    }
    session.tick(dt);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AudioService.instance.resume();
    } else {
      session.pause();
      AudioService.instance.suspend();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    session.removeListener(_onSession);
    if (!_replacing) {
      // Going back to the menus (the next level keeps landscape + its music).
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      AudioService.instance.playMusic('music_menu');
    }
    // State changes must not happen while the tree is being torn down.
    final app = _app;
    final s = session;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      s.abandon();
      s.dispose();
      app.poke();
    });
    super.dispose();
  }

  void _exit() {
    session.abandon();
    // PopScope(canPop: false) would swallow maybePop(); pop explicitly.
    Navigator.of(context).pop();
  }

  void _restart() {
    setState(() => _showResults = false);
    session.restart();
  }

  void _next() {
    final n = _app.repo.next(widget.meta);
    if (n == null || !_app.isLevelUnlocked(n)) {
      _exit();
      return;
    }
    _replacing = true;
    Navigator.of(context).pushReplacement(GameScreen.route(n));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final st = session.state;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (st == SessionState.paused || st == SessionState.error || st == SessionState.completed) {
          _exit();
        } else {
          session.pause();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _GamePainter(session, RenderOptions(highQuality: s.highGraphics, hazardPatterns: s.hazardPatterns, drawDistance: s.highGraphics ? 115 : 80)),
              size: Size.infinite,
            ),
          ),
          if (st == SessionState.respawning) const IgnorePointer(child: _DamageVignette()),
          if (session.world != null && (st == SessionState.playing || st == SessionState.ready || st == SessionState.respawning))
            TouchControls(session: session, leftHanded: s.leftHanded, scale: s.controlScale, doubleJump: widget.meta.doubleJump),
          if (session.world != null && st != SessionState.error)
            SafeArea(
              child: GameHud(
                session: session,
                onPause: session.pause,
                onRecenter: session.recenterCamera,
                leftHanded: s.leftHanded,
              ),
            ),
          if (st == SessionState.ready)
            IgnorePointer(
              child: ValueListenableBuilder<int>(
                valueListenable: session.frame,
                builder: (_, __, ___) => CountdownOverlay(value: session.countdown, meta: widget.meta),
              ),
            ),
          if (st == SessionState.loading) const LoadingOverlay(),
          if (st == SessionState.error)
            ErrorOverlay(message: session.error ?? 'Unknown error', onRetry: session.load, onExit: _exit),
          if (st == SessionState.paused)
            PauseOverlay(
              meta: widget.meta,
              session: session,
              onResume: session.resume,
              onRestart: _restart,
              onExit: _exit,
            ),
          if (_showResults && session.rewards != null && session.result != null)
            ResultsOverlay(
              meta: widget.meta,
              result: session.result!,
              rewards: session.rewards!,
              hasNext: () {
                final n = app.repo.next(widget.meta);
                return n != null && app.isLevelUnlocked(n);
              }(),
              onNext: _next,
              onReplay: _restart,
              onHome: _exit,
            ),
        ]),
      ),
    );
  }
}

class _GamePainter extends CustomPainter {
  final GameSession session;
  final RenderOptions options;
  late final SceneRenderer renderer;

  _GamePainter(this.session, this.options) : super(repaint: session.frame) {
    renderer = SceneRenderer(session.cam, session.theme, options: options);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = session.world;
    if (w == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = session.theme.skyBottom);
      return;
    }
    renderer.options = options;
    renderer.render(canvas, size, world: w, avatar: session.avatarParts(), particles: session.particles, time: session.renderTime);
  }

  @override
  bool shouldRepaint(covariant _GamePainter oldDelegate) =>
      oldDelegate.options.highQuality != options.highQuality || oldDelegate.options.hazardPatterns != options.hazardPatterns;
}

class _DamageVignette extends StatelessWidget {
  const _DamageVignette();
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.55, end: 0),
      duration: const Duration(milliseconds: 900),
      builder: (_, v, __) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(colors: [Colors.transparent, T.red.withOpacity(v)], stops: const [0.55, 1]),
        ),
      ),
    );
  }
}

/// Top HUD: pause, level, timer, coins, progress, toasts and hints.
class GameHud extends StatelessWidget {
  final GameSession session;
  final VoidCallback onPause;
  final VoidCallback onRecenter;
  final bool leftHanded;
  const GameHud({super.key, required this.session, required this.onPause, required this.onRecenter, required this.leftHanded});

  @override
  Widget build(BuildContext context) {
    final w = session.world!;
    final meta = session.meta;
    return Stack(children: [
      // Top bar
      Positioned(
        left: 12,
        right: 12,
        top: 8,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RoundIconButton(icon: Icons.pause_rounded, onTap: onPause, tooltip: 'Pause'),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: T.navy.withOpacity(0.75), borderRadius: BorderRadius.circular(14)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(meta.id, style: T.num(T.yellow, 16)),
              const SizedBox(width: 8),
              Text(meta.name, style: T.bodyStyle(Colors.white, 14, FontWeight.w600)),
            ]),
          ),
          const Spacer(),
          ValueListenableBuilder<int>(
            valueListenable: session.frame,
            builder: (_, __, ___) => _TimerChip(session: session),
          ),
          const Spacer(),
          StatPill(leading: const CoinIcon(size: 30), value: '${session.coins}/${meta.coins}'),
          const SizedBox(width: 8),
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(color: T.navy.withOpacity(0.75), borderRadius: BorderRadius.circular(14)),
            child: GemIcon(found: session.gem, size: 24),
          ),
        ]),
      ),
      // Progress bar with checkpoint markers
      Positioned(
        left: 80,
        right: 80,
        top: 58,
        child: ValueListenableBuilder<int>(
          valueListenable: session.frame,
          builder: (_, __, ___) => _ProgressStrip(progress: w.progress, marks: w.checkpointMarks, active: w.activeCheckpoint?.index ?? 0),
        ),
      ),
      // Recenter camera
      Positioned(
        right: leftHanded ? null : 30,
        left: leftHanded ? 30 : null,
        bottom: 180,
        child: RoundIconButton(icon: Icons.center_focus_strong_rounded, onTap: onRecenter, size: 42, tooltip: 'Recenter camera'),
      ),
      // Toast
      if (session.toast != null)
        Positioned(
          left: 0,
          right: 0,
          top: 96,
          child: IgnorePointer(
            child: Center(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(session.toast!.at),
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 260),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: Color(session.toast!.color),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Text(session.toast!.text, style: T.num(Colors.white, 20).copyWith(shadows: T.textOutline)),
                ),
              ),
            ),
          ),
        ),
      // Hint
      if (session.hint != null)
        Positioned(
          left: 150,
          right: 150,
          bottom: 22,
          child: IgnorePointer(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(color: T.navy.withOpacity(0.82), borderRadius: BorderRadius.circular(16)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lightbulb_rounded, color: T.yellow, size: 22),
                  const SizedBox(width: 8),
                  Flexible(child: Text(session.hint!, style: T.bodyStyle(Colors.white, 14.5, FontWeight.w600))),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _TimerChip extends StatelessWidget {
  final GameSession session;
  const _TimerChip({required this.session});

  @override
  Widget build(BuildContext context) {
    final stage = session.stageTimer;
    final lava = session.lavaGap;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(color: T.navy.withOpacity(0.75), borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.timer_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 6),
          Text(formatTime(session.runTime), style: T.num(Colors.white, 22).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      ),
      if (stage != null)
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(color: stage < 10 ? T.red : T.orange, borderRadius: BorderRadius.circular(12)),
          child: Text('FINAL STAGE ${stage.ceil()}s', style: T.num(Colors.white, 15)),
        ),
      if (lava != null)
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(color: lava < 4 ? T.red : T.orange, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 16),
            const SizedBox(width: 4),
            Text('LAVA ${math.max(0, lava).toStringAsFixed(1)} m BELOW', style: T.num(Colors.white, 13)),
          ]),
        ),
    ]);
  }
}

class _ProgressStrip extends StatelessWidget {
  final double progress;
  final List<double> marks;
  final int active;
  const _ProgressStrip({required this.progress, required this.marks, required this.active});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      return SizedBox(
        height: 22,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 0, right: 0, top: 7, child: FatBar(value: progress, color: T.green, track: const Color(0x55000000), height: 9)),
          for (var i = 0; i < marks.length; i++)
            Positioned(
              left: w * marks[i] - 8,
              top: 2,
              child: Icon(Icons.flag_rounded, size: 18, color: i < active ? T.green : Colors.white, shadows: T.textOutline),
            ),
          Positioned(left: w - 10, top: 1, child: const Icon(Icons.sports_score_rounded, size: 20, color: T.yellow, shadows: T.textOutline)),
          Positioned(
            left: (w * progress - 9).clamp(-9.0, w - 9).toDouble(),
            top: 0,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(color: T.sky, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
            ),
          ),
        ]),
      );
    });
  }
}
