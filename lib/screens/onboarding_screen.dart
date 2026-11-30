import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../game/engine/avatar_model.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/scene_view.dart';
import 'game/game_screen.dart';
import 'home/home_shell.dart';

class _Page {
  final String title;
  final String body;
  final AvatarPose pose;
  final String theme;
  final List<(IconData, String)> tips;
  const _Page(this.title, this.body, this.pose, this.theme, this.tips);
}

const _pages = [
  _Page('RUN & JUMP', 'Drag the left side of the screen to run. Tap the big green button to jump across gaps.', AvatarPose.run, 'sky', [
    (Icons.gamepad_rounded, 'Left thumb: move'),
    (Icons.keyboard_double_arrow_up_rounded, 'Right thumb: jump'),
    (Icons.threesixty_rounded, 'Drag the right side to turn the camera'),
  ]),
  _Page('CHECKPOINTS', 'Touch a flag to save your progress. If you fall, you pop right back at the last flag. No lives, no stress!', AvatarPose.jump, 'lava', [
    (Icons.flag_rounded, 'Flags turn green when saved'),
    (Icons.replay_rounded, 'Falling just respawns you'),
    (Icons.timer_rounded, 'Beat target times for gold'),
  ]),
  _Page('COLLECT & STYLE', 'Grab coins, find each level\'s hidden gem and unlock skins, hats, trails and victory moves.', AvatarPose.emote, 'neon', [
    (Icons.monetization_on_rounded, 'Coins buy cosmetics only'),
    (Icons.diamond_rounded, 'One hidden gem per level'),
    (Icons.task_alt_rounded, 'Daily missions give bonus coins'),
  ]),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pc = PageController();
  int _page = 0;

  void _finish({required bool play}) {
    final app = context.read<AppState>();
    app.completeOnboarding();
    final nav = Navigator.of(context);
    nav.pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
    if (play && app.repo.levels.isNotEmpty) {
      nav.push(GameScreen.route(app.repo.levels.first));
    }
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = context.select<AppState, AvatarLook>((s) => s.look);
    final last = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: T.bgDeep,
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _finish(play: false),
              child: Text('SKIP', style: T.num(Colors.white, 16)),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pc,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) {
                final p = _pages[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(T.radiusLg),
                        child: AvatarScene(look: look, pose: p.pose, theme: p.theme, distance: 6.2, pitch: 0.28),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(p.title, style: T.h1().copyWith(shadows: T.textOutline)),
                    const SizedBox(height: 8),
                    Text(p.body, textAlign: TextAlign.center, style: T.bodyStyle(Colors.white, 16, FontWeight.w600)),
                    const SizedBox(height: 14),
                    Panel(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Column(children: [
                        for (final tip in p.tips)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(children: [
                              Icon(tip.$1, color: T.sky, size: 24),
                              const SizedBox(width: 10),
                              Expanded(child: Text(tip.$2, style: T.bodyStyle(T.ink, 15, FontWeight.w600))),
                            ]),
                          ),
                      ]),
                    ),
                  ]),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _pages.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == _page ? 26 : 10,
                height: 10,
                decoration: BoxDecoration(color: i == _page ? T.yellow : Colors.white54, borderRadius: BorderRadius.circular(6)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
            child: ArcadeButton(
              label: last ? 'START TRAINING' : 'NEXT',
              icon: last ? Icons.play_arrow_rounded : Icons.arrow_forward_rounded,
              onTap: () {
                if (last) {
                  _finish(play: true);
                } else {
                  _pc.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
                }
              },
            ),
          ),
        ]),
      ),
    );
  }
}
