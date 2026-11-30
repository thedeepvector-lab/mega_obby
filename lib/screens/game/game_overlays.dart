import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/economy.dart';
import '../../game/engine/avatar_model.dart';
import '../../game/engine/level_data.dart';
import '../../game/session/game_session.dart';
import '../../services/audio_service.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/scene_view.dart';

class LoadingOverlay extends StatelessWidget {
  const LoadingOverlay({super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: T.bgDeep,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: 46, height: 46, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 5)),
            const SizedBox(height: 16),
            Text('LOADING LEVEL…', style: T.num(Colors.white, 20).copyWith(shadows: T.textOutline)),
          ]),
        ),
      );
}

class ErrorOverlay extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onExit;
  const ErrorOverlay({super.key, required this.message, required this.onRetry, required this.onExit});
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: T.navy.withOpacity(0.92),
        child: Center(
          child: SizedBox(
            width: 420,
            child: Panel(
              padding: const EdgeInsets.all(22),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off_rounded, size: 46, color: T.red),
                const SizedBox(height: 8),
                Text('Level failed to load', style: T.h2()),
                const SizedBox(height: 6),
                Text(message, textAlign: TextAlign.center, style: T.bodyStyle(T.ink2, 14)),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: ArcadeButton(label: 'EXIT', color: T.red, edge: T.redEdge, onTap: onExit, height: 48, fontSize: 18)),
                  const SizedBox(width: 12),
                  Expanded(child: ArcadeButton(label: 'RETRY', icon: Icons.refresh_rounded, onTap: onRetry, height: 48, fontSize: 18)),
                ]),
              ]),
            ),
          ),
        ),
      );
}

class CountdownOverlay extends StatelessWidget {
  final double value;
  final LevelMeta meta;
  const CountdownOverlay({super.key, required this.value, required this.meta});

  @override
  Widget build(BuildContext context) {
    final n = value.ceil();
    final frac = value - value.floor();
    final text = n >= 1 ? '$n' : 'GO!';
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${meta.id}  ${meta.name.toUpperCase()}', style: T.num(Colors.white, 22).copyWith(shadows: T.textOutline)),
        const SizedBox(height: 6),
        Transform.scale(
          scale: 1 + frac * 0.6,
          child: Text(text, style: T.num(T.yellow, 96).copyWith(shadows: const [
            Shadow(color: Color(0xFFB36B00), offset: Offset(0, 5)),
            Shadow(color: Color(0x66000000), offset: Offset(0, 8), blurRadius: 12),
          ])),
        ),
        if (meta.boss) Tag('Boss challenge', color: T.red, textColor: Colors.white, icon: Icons.whatshot_rounded),
      ]),
    );
  }
}

class PauseOverlay extends StatelessWidget {
  final LevelMeta meta;
  final GameSession session;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onExit;
  const PauseOverlay({super.key, required this.meta, required this.session, required this.onResume, required this.onRestart, required this.onExit});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    return ColoredBox(
      color: T.navy.withOpacity(0.72),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 300,
                child: Panel(
                  padding: const EdgeInsets.all(18),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('PAUSED', style: T.h1(T.ink)),
                    const SizedBox(height: 4),
                    Text('${meta.id} · ${meta.name}', style: T.bodyStyle(T.ink2, 14, FontWeight.w600)),
                    const SizedBox(height: 12),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      _Stat(icon: Icons.timer_rounded, value: formatTime(session.runTime)),
                      _Stat(icon: Icons.monetization_on_rounded, value: '${session.coins}', color: T.orange),
                      _Stat(icon: Icons.replay_rounded, value: '${session.deaths}', color: T.red),
                    ]),
                    const SizedBox(height: 16),
                    ArcadeButton(label: 'RESUME', icon: Icons.play_arrow_rounded, onTap: onResume, height: 52),
                    const SizedBox(height: 10),
                    ArcadeButton(label: 'RESTART', icon: Icons.refresh_rounded, color: T.orange, edge: T.orangeEdge, onTap: onRestart, height: 46, fontSize: 18),
                    const SizedBox(height: 10),
                    ArcadeButton(label: 'EXIT LEVEL', icon: Icons.home_rounded, color: T.red, edge: T.redEdge, onTap: onExit, height: 46, fontSize: 18),
                  ]),
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: 300,
                child: Panel(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('QUICK SETTINGS', style: T.h3()),
                    _SliderRow(
                      icon: Icons.music_note_rounded,
                      label: 'Music',
                      value: s.musicVolume,
                      onChanged: (v) => app.updateSettings((x) => x.musicVolume = v),
                    ),
                    _SliderRow(
                      icon: Icons.volume_up_rounded,
                      label: 'Sound effects',
                      value: s.sfxVolume,
                      onChanged: (v) => app.updateSettings((x) => x.sfxVolume = v),
                    ),
                    _SliderRow(
                      icon: Icons.threesixty_rounded,
                      label: 'Camera speed',
                      value: (s.cameraSensitivity - 0.4) / 2.1,
                      onChanged: (v) => app.updateSettings((x) => x.cameraSensitivity = 0.4 + v * 2.1),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text('Left-handed controls', style: T.bodyStyle(T.ink, 14, FontWeight.w600)),
                      value: s.leftHanded,
                      onChanged: (v) => app.updateSettings((x) => x.leftHanded = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text('Vibration', style: T.bodyStyle(T.ink, 14, FontWeight.w600)),
                      value: s.vibration,
                      onChanged: (v) => app.updateSettings((x) => x.vibration = v),
                    ),
                  ]),
                ),
              ),
            ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color color;
  const _Stat({required this.icon, required this.value, this.color = T.sky});
  @override
  Widget build(BuildContext context) => Column(children: [
        Icon(icon, color: color, size: 22),
        Text(value, style: T.num(T.ink, 17)),
      ]);
}

class _SliderRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  const _SliderRow({required this.icon, required this.label, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: T.ink2, size: 20),
        const SizedBox(width: 8),
        SizedBox(width: 92, child: Text(label, style: T.bodyStyle(T.ink, 13.5, FontWeight.w600))),
        Expanded(child: Slider(value: value < 0 ? 0 : (value > 1 ? 1 : value), onChanged: onChanged)),
      ]);
}

/// Victory screen: stars, medal, time, reward count-up and next actions.
class ResultsOverlay extends StatelessWidget {
  final LevelMeta meta;
  final RunResult result;
  final RewardSummary rewards;
  final bool hasNext;
  final VoidCallback onNext;
  final VoidCallback onReplay;
  final VoidCallback onHome;

  const ResultsOverlay({
    super.key,
    required this.meta,
    required this.result,
    required this.rewards,
    required this.hasNext,
    required this.onNext,
    required this.onReplay,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final rec = app.data.recordOrNull(meta.id);
    final medalName = switch (rewards.medal) { Medal.gold => 'GOLD', Medal.silver => 'SILVER', _ => 'BRONZE' };
    return ColoredBox(
      color: T.navy.withOpacity(0.78),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // Header band
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(
                    color: T.purple,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusLg)),
                  ),
                  child: Text('LEVEL COMPLETED!', textAlign: TextAlign.center, style: T.h1(T.yellow).copyWith(fontSize: 30, shadows: T.textOutline)),
                ),
                Container(
                  decoration: const BoxDecoration(
                    color: T.card,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(T.radiusLg)),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // Left: avatar + stars + medal
                    Expanded(
                      flex: 5,
                      child: Column(children: [
                        _AnimatedStars(stars: rewards.stars),
                        SizedBox(
                          height: 170,
                          child: AvatarScene(
                            look: app.look,
                            pose: AvatarPose.emote,
                            stage: false,
                            autoRotate: false,
                            interactive: false,
                            distance: 4.4,
                            pitch: 0.12,
                            theme: meta.theme,
                          ),
                        ),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          MedalBadge(stars: rewards.stars, size: 30),
                          const SizedBox(width: 8),
                          Text('$medalName MEDAL', style: T.num(medalColor(rewards.stars) == T.silver ? T.ink2 : T.orange, 18)),
                        ]),
                      ]),
                    ),
                    const SizedBox(width: 16),
                    // Right: time + rewards + buttons
                    Expanded(
                      flex: 6,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Text('TIME', style: T.label()),
                          const SizedBox(width: 8),
                          Text(formatTime(result.time), style: T.num(T.ink, 26)),
                          const SizedBox(width: 8),
                          if (rewards.newBest && rewards.previousBest != null)
                            const Tag('New best!', color: T.green, textColor: Colors.white, icon: Icons.bolt_rounded)
                          else if (rewards.firstClear)
                            const Tag('First clear', color: T.sky, textColor: Colors.white),
                        ]),
                        Text(
                          'Best ${formatTime(rec?.bestTime)} · Gold < ${formatTime(meta.gold.toDouble())} · Falls ${result.deaths}',
                          style: T.bodyStyle(T.ink2, 13, FontWeight.w600),
                        ),
                        const SizedBox(height: 10),
                        Text('YOUR REWARDS', style: T.h3(T.orange)),
                        const SizedBox(height: 6),
                        _RewardRow(icon: const CoinIcon(size: 26), label: 'Level complete', value: rewards.baseCoins, delay: 0),
                        _RewardRow(icon: const CoinIcon(size: 26), label: 'Coins collected (${result.coins}/${meta.coins})', value: rewards.pickupCoins, delay: 1),
                        if (rewards.gemCoins > 0) _RewardRow(icon: const GemIcon(size: 26), label: 'Hidden gem', value: rewards.gemCoins, delay: 2),
                        if (rewards.medalBonus > 0) _RewardRow(icon: const MedalBadge(stars: 3, size: 24), label: 'Gold medal bonus', value: rewards.medalBonus, delay: 3),
                        if (rewards.levelUpCoins > 0)
                          _RewardRow(icon: const Icon(Icons.trending_up_rounded, color: T.green, size: 26), label: 'Level up! (Lv ${rewards.levelAfter})', value: rewards.levelUpCoins, delay: 4),
                        _RewardRow(icon: const Icon(Icons.auto_awesome_rounded, color: T.purple, size: 24), label: 'Experience', value: rewards.xp, delay: 5, suffix: ' XP'),
                        for (final a in rewards.achievements)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Tag('Achievement: $a', color: T.yellow, textColor: T.ink, icon: Icons.emoji_events_rounded),
                          ),
                        for (final m in rewards.challengesCompleted)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Tag('Mission done: $m', color: T.purple, textColor: Colors.white, icon: Icons.task_alt_rounded),
                          ),
                        if (rewards.worldUnlocked)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Tag('New world unlocked!', color: T.green, textColor: Colors.white, icon: Icons.public_rounded),
                          ),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(
                            flex: 2,
                            child: ArcadeButton(label: '', icon: Icons.home_rounded, color: T.blue, edge: T.blueEdge, onTap: onHome, height: 52, semanticLabel: 'Home'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ArcadeButton(label: '', icon: Icons.refresh_rounded, color: T.orange, edge: T.orangeEdge, onTap: onReplay, height: 52, semanticLabel: 'Replay'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 5,
                            child: ArcadeButton(
                              label: hasNext ? 'NEXT' : 'DONE',
                              icon: hasNext ? Icons.arrow_forward_rounded : Icons.check_rounded,
                              color: T.yellow,
                              edge: T.yellowEdge,
                              textColor: Colors.white,
                              onTap: hasNext ? onNext : onHome,
                              height: 52,
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedStars extends StatelessWidget {
  final int stars;
  const _AnimatedStars({required this.stars});
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < 3; i++)
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: 500 + i * 260),
          curve: Interval(i * 0.3, 1, curve: Curves.elasticOut),
          onEnd: () {
            if (i < stars) AudioService.instance.play(Sfx.coin, volume: 0.6);
          },
          builder: (_, v, __) => Transform.scale(
            scale: v,
            child: Padding(
              padding: EdgeInsets.only(bottom: i == 1 ? 14 : 0),
              child: Icon(
                Icons.star_rounded,
                size: i == 1 ? 64 : 50,
                color: i < stars ? T.gold : const Color(0xFFE3E9F3),
                shadows: i < stars ? const [Shadow(color: Color(0xFFD99A00), offset: Offset(0, 3))] : null,
              ),
            ),
          ),
        ),
    ]);
  }
}

class _RewardRow extends StatelessWidget {
  final Widget icon;
  final String label;
  final int value;
  final int delay;
  final String suffix;
  const _RewardRow({required this.icon, required this.label, required this.value, required this.delay, this.suffix = ''});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(width: 30, child: Center(child: icon)),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: T.bodyStyle(T.ink, 14.5, FontWeight.w600))),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.toDouble()),
          duration: Duration(milliseconds: 700 + delay * 150),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => Text('+${v.round()}$suffix', style: T.num(T.orange, 18)),
        ),
      ]),
    );
  }
}
