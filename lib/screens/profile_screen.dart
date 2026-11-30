import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/achievements.dart';
import '../game/engine/avatar_model.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/scene_view.dart';
import 'settings_screen.dart';

/// Player profile: level, XP, statistics and achievements.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _rename(BuildContext context, AppState app) async {
    final ctrl = TextEditingController(text: app.data.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusLg)),
        title: Text('Display name', style: T.h2()),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 16,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Your name', helperText: 'Stays on this device only.'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    if (name != null) app.setDisplayName(name);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final d = app.data;
    final (lvl, into, need) = app.levelProgress;
    final st = d.stats;
    final minutes = (st.playSeconds / 60).floor();
    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(
        backgroundColor: T.bg,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('PROFILE', style: T.h2(Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 30), children: [
        Panel(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            SizedBox(
              width: 120,
              height: 150,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AvatarScene(look: app.look, pose: AvatarPose.idle, distance: 4.6, pitch: 0.16, interactive: false),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(d.displayName, style: T.h2(), overflow: TextOverflow.ellipsis)),
                  IconButton(onPressed: () => _rename(context, app), icon: const Icon(Icons.edit_rounded, size: 20, color: T.ink2), tooltip: 'Rename'),
                ]),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: T.yellow, borderRadius: BorderRadius.circular(10)),
                    child: Text('LEVEL $lvl', style: T.num(T.ink, 15)),
                  ),
                  const SizedBox(width: 8),
                  Text('$into / $need XP', style: T.bodyStyle(T.ink2, 13, FontWeight.w600)),
                ]),
                const SizedBox(height: 8),
                FatBar(value: into / need, color: T.green, track: T.line, height: 12),
                const SizedBox(height: 10),
                Row(children: [
                  const CoinIcon(size: 22),
                  const SizedBox(width: 6),
                  Text(formatInt(d.coins), style: T.num(T.ink, 17)),
                  const SizedBox(width: 14),
                  const Icon(Icons.star_rounded, color: T.gold, size: 24),
                  Text('${d.totalStars}', style: T.num(T.ink, 17)),
                ]),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Text('STATISTICS', style: T.h3(Colors.white)),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.15,
          children: [
            _StatTile(Icons.flag_rounded, '${d.completedCount}/30', 'Levels done', T.green),
            _StatTile(Icons.workspace_premium_rounded, '${d.goldCount}', 'Gold medals', T.gold),
            _StatTile(Icons.diamond_rounded, '${d.gemCount}', 'Gems found', T.gem),
            _StatTile(Icons.keyboard_double_arrow_up_rounded, formatInt(st.jumps), 'Jumps', T.sky),
            _StatTile(Icons.replay_rounded, formatInt(st.falls), 'Falls', T.red),
            _StatTile(Icons.monetization_on_rounded, formatInt(st.lifetimeCoins), 'Coins earned', T.orange),
            _StatTile(Icons.schedule_rounded, '${minutes}m', 'Play time', T.teal),
            _StatTile(Icons.shield_rounded, '${st.noFallRuns}', 'No-fall runs', T.purple),
            _StatTile(Icons.task_alt_rounded, '${st.missionsClaimed}', 'Missions', T.pink),
          ],
        ),
        const SizedBox(height: 14),
        Row(children: [
          Text('ACHIEVEMENTS', style: T.h3(Colors.white)),
          const Spacer(),
          Tag('${d.achievements.length}/${Achievements.all.length}', color: T.navy, textColor: Colors.white),
        ]),
        const SizedBox(height: 8),
        for (final a in Achievements.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _AchievementRow(a: a, done: d.achievements.contains(a.id), progress: a.progress(d)),
          ),
      ]),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const _StatTile(this.icon, this.value, this.label, this.color);
  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.all(8),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: color, size: 24),
          FittedBox(child: Text(value, style: T.num(T.ink, 18))),
          FittedBox(child: Text(label, style: T.bodyStyle(T.ink2, 11.5, FontWeight.w600))),
        ]),
      );
}

class _AchievementRow extends StatelessWidget {
  final Achievement a;
  final bool done;
  final int progress;
  const _AchievementRow({required this.a, required this.done, required this.progress});
  @override
  Widget build(BuildContext context) {
    final p = progress > a.target ? a.target : progress;
    return Panel(
      padding: const EdgeInsets.all(12),
      borderColor: done ? T.gold : null,
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: done ? T.gold : T.cardAlt, borderRadius: BorderRadius.circular(14)),
          child: Icon(done ? Icons.emoji_events_rounded : Icons.lock_outline_rounded, color: done ? Colors.white : T.muted, size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.title, style: T.bodyStyle(T.ink, 15, FontWeight.w700)),
            Text(a.description, style: T.bodyStyle(T.ink2, 12.5)),
            if (!done) ...[
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: FatBar(value: p / a.target, color: T.sky, track: T.line, height: 8)),
                const SizedBox(width: 8),
                Text('$p/${a.target}', style: T.num(T.ink2, 12)),
              ]),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        Column(children: [
          const CoinIcon(size: 18),
          Text('${a.coins}', style: T.num(done ? T.green : T.ink2, 13)),
        ]),
      ]),
    );
  }
}
