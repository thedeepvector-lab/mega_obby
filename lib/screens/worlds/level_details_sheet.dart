import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../game/engine/level_data.dart';
import '../../services/level_repository.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../game/game_screen.dart';

Future<void> showLevelDetails(BuildContext context, LevelMeta meta) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => LevelDetailsSheet(meta: meta),
  );
}

/// Level details: difficulty, best time, medals, objectives and Play.
class LevelDetailsSheet extends StatelessWidget {
  final LevelMeta meta;
  const LevelDetailsSheet({super.key, required this.meta});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rec = app.data.recordOrNull(meta.id);
    final unlocked = app.isLevelUnlocked(meta);
    final world = LevelRepository.worlds[meta.world - 1];
    String lockReason() {
      if (!app.isWorldUnlocked(meta.world)) return 'Unlock ${world.name} first.';
      final prev = app.repo.byNumber(meta.number - 1);
      return prev == null ? 'Locked' : 'Complete ${prev.id} ${prev.name} to unlock.';
    }

    return Container(
      decoration: const BoxDecoration(color: T.card, borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusLg))),
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: T.line, borderRadius: BorderRadius.circular(4)))),
        const SizedBox(height: 14),
        Row(children: [
          Container(
            width: 64,
            height: 58,
            decoration: BoxDecoration(color: unlocked ? T.sky : T.grey, borderRadius: BorderRadius.circular(16), border: Border.all(color: T.skyLight, width: 4)),
            alignment: Alignment.center,
            child: Text(meta.id, style: T.num(Colors.white, 22).copyWith(shadows: T.textOutline)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(meta.name, style: T.h2()),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                Tag(world.name),
                Tag(meta.difficultyLabel, color: _diffColor(meta.difficulty).withOpacity(0.15), textColor: _diffColor(meta.difficulty)),
                if (meta.boss) const Tag('Boss', color: T.red, textColor: Colors.white, icon: Icons.whatshot_rounded),
                if (meta.doubleJump) const Tag('Double jump', color: T.purple, textColor: Colors.white),
              ]),
            ]),
          ),
          if (rec?.completed == true) StarRow(stars: rec!.stars, size: 26),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _InfoTile(icon: Icons.timer_rounded, label: 'BEST TIME', value: formatTime(rec?.bestTime), color: T.sky)),
          const SizedBox(width: 8),
          Expanded(child: _InfoTile(icon: Icons.hourglass_bottom_rounded, label: 'PAR TIME', value: formatTime(meta.expected.toDouble()), color: T.purple)),
          const SizedBox(width: 8),
          Expanded(child: _InfoTile(icon: Icons.monetization_on_rounded, label: 'COINS', value: '${rec?.bestCoins ?? 0}/${meta.coins}', color: T.orange)),
        ]),
        const SizedBox(height: 14),
        Text('MEDAL TARGETS', style: T.label()),
        const SizedBox(height: 6),
        Row(children: [
          _MedalTarget(stars: 3, label: 'Gold', time: '< ${formatTime(meta.gold.toDouble())}'),
          _MedalTarget(stars: 2, label: 'Silver', time: '< ${formatTime(meta.silver.toDouble())}'),
          const _MedalTarget(stars: 1, label: 'Bronze', time: 'Any finish'),
        ]),
        const SizedBox(height: 14),
        Text('OBJECTIVES', style: T.label()),
        const SizedBox(height: 4),
        _Objective(done: rec?.completed == true, text: 'Reach the finish line'),
        _Objective(done: (rec?.bestCoins ?? 0) >= meta.coins, text: 'Collect all ${meta.coins} coins in one run'),
        _Objective(done: rec?.gem == true, text: 'Find the hidden gem (look off the main path)'),
        _Objective(done: rec?.noFall == true, text: 'Finish without falling'),
        _Objective(done: rec?.stars == 3, text: 'Earn the gold medal'),
        const SizedBox(height: 16),
        if (!unlocked)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.lock_rounded, color: T.red, size: 18),
              const SizedBox(width: 6),
              Flexible(child: Text(lockReason(), style: T.bodyStyle(T.red, 14, FontWeight.w700))),
            ]),
          ),
        ArcadeButton(
          label: rec?.completed == true ? 'PLAY AGAIN' : 'PLAY',
          icon: Icons.play_arrow_rounded,
          onTap: unlocked
              ? () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(GameScreen.route(meta));
                }
              : null,
        ),
      ]),
    );
  }

  Color _diffColor(int d) => d <= 2 ? T.green : (d == 3 ? T.orange : T.red);
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _InfoTile({required this.icon, required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 2),
          Text(label, style: T.label(color).copyWith(fontSize: 10.5)),
          FittedBox(child: Text(value, style: T.num(T.ink, 17))),
        ]),
      );
}

class _MedalTarget extends StatelessWidget {
  final int stars;
  final String label;
  final String time;
  const _MedalTarget({required this.stars, required this.label, required this.time});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Row(children: [
          MedalBadge(stars: stars, size: 26),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: T.bodyStyle(T.ink, 12.5, FontWeight.w700)),
              Text(time, style: T.bodyStyle(T.ink2, 12)),
            ]),
          ),
        ]),
      );
}

class _Objective extends StatelessWidget {
  final bool done;
  final String text;
  const _Objective({required this.done, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: done ? T.green : T.muted, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: T.bodyStyle(done ? T.ink : T.ink2, 14, FontWeight.w600))),
        ]),
      );
}
