import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../game/engine/avatar_model.dart';
import '../../services/level_repository.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/scene_view.dart';
import '../game/game_screen.dart';
import '../missions_screen.dart';
import '../profile_screen.dart';
import '../settings_screen.dart';
import '../worlds/level_details_sheet.dart';

class HomeTab extends StatelessWidget {
  final void Function(int tab, {int? world}) onNavigate;
  const HomeTab({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final next = app.nextUp;
    final (lvl, into, need) = app.levelProgress;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        // ---------------------------------------------------------------- top bar
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
          child: Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.only(left: 4, right: 12),
                  decoration: BoxDecoration(color: T.navy.withOpacity(0.86), borderRadius: BorderRadius.circular(24)),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: T.yellow, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5)),
                      alignment: Alignment.center,
                      child: Text('$lvl', style: T.num(T.ink, 17)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(app.data.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.num(Colors.white, 15)),
                        const SizedBox(height: 3),
                        FatBar(value: into / need, color: T.green, track: Colors.white24, height: 7),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CoinPill(coins: app.coins, onTap: () => onNavigate(3)),
            const SizedBox(width: 8),
            RoundIconButton(
              icon: Icons.settings_rounded,
              tooltip: 'Settings',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ]),
        ),
        // ---------------------------------------------------------------- hero
        Expanded(
          child: Stack(children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(T.radiusLg),
                  child: AvatarScene(look: app.look, pose: AvatarPose.idle, theme: 'sky', distance: 6.4, pitch: 0.26, targetY: 1.2),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 24,
              right: 24,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(color: T.navy.withOpacity(0.55), borderRadius: BorderRadius.circular(16)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.shield_rounded, color: T.green, size: 22),
                      const SizedBox(width: 6),
                      Text('SAFE ZONE', style: T.num(T.green, 17)),
                      const SizedBox(width: 6),
                      Text('drag to spin', style: T.bodyStyle(Colors.white, 12.5, FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 22,
              top: 64,
              child: _HeroButton(
                icon: Icons.card_giftcard_rounded,
                label: 'DAILY\nREWARD',
                color: T.purple,
                badge: app.canClaimDailyReward ? 1 : 0,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MissionsScreen())),
              ),
            ),
            Positioned(
              left: 22,
              top: 64,
              child: _HeroButton(
                icon: Icons.task_alt_rounded,
                label: 'MISSIONS',
                color: T.orange,
                badge: app.claimableMissions,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MissionsScreen())),
              ),
            ),
          ]),
        ),
        // ---------------------------------------------------------------- actions
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(children: [
            if (next != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Tag('Next: ${next.id}', color: T.navy, textColor: T.yellow),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(next.name, overflow: TextOverflow.ellipsis, style: T.num(Colors.white, 18).copyWith(shadows: T.textOutline)),
                  ),
                ]),
              ),
            ArcadeButton(
              label: 'PLAY',
              icon: Icons.play_arrow_rounded,
              height: 66,
              fontSize: 32,
              onTap: next == null ? null : () => Navigator.of(context).push(GameScreen.route(next)),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: ArcadeButton(
                  label: 'WORLDS',
                  icon: Icons.public_rounded,
                  color: T.blue,
                  edge: T.blueEdge,
                  height: 50,
                  fontSize: 18,
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ArcadeButton(
                  label: 'AVATAR',
                  icon: Icons.checkroom_rounded,
                  color: T.orange,
                  edge: T.orangeEdge,
                  height: 50,
                  fontSize: 18,
                  onTap: () => onNavigate(2),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (final w in LevelRepository.worlds) ...[
                Expanded(child: _WorldChip(world: w, onTap: () => onNavigate(1, world: w.id))),
                if (w.id != LevelRepository.worlds.last.id) const SizedBox(width: 8),
              ],
            ]),
            if (next != null)
              TextButton(
                onPressed: () => showLevelDetails(context, next),
                child: Text('LEVEL DETAILS', style: T.num(Colors.white, 14).copyWith(shadows: T.textOutline)),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _HeroButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final int badge;
  final VoidCallback onTap;
  const _HeroButton({required this.icon, required this.label, required this.color, required this.badge, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 76,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 4))],
          ),
          child: Column(children: [
            Icon(icon, color: Colors.white, size: 32, shadows: T.textOutline),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: T.num(Colors.white, 11.5).copyWith(height: 1.05)),
          ]),
        ),
        if (badge > 0) Positioned(right: -6, top: -8, child: CountBadge(count: badge)),
      ]),
    );
  }
}

class _WorldChip extends StatelessWidget {
  final WorldInfo world;
  final VoidCallback onTap;
  const _WorldChip({required this.world, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final unlocked = app.isWorldUnlocked(world.id);
    final stars = app.data.starsInWorld(world.id);
    final color = switch (world.theme) { 'lava' => T.red, 'neon' => T.purple, _ => T.sky };
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(unlocked ? Icons.public_rounded : Icons.lock_rounded, size: 16, color: unlocked ? color : T.muted),
          const SizedBox(width: 4),
          Flexible(child: Text('W${world.id}', style: T.num(unlocked ? color : T.muted, 15))),
        ]),
        const SizedBox(height: 2),
        Text(world.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.bodyStyle(T.ink, 11.5, FontWeight.w700)),
        const SizedBox(height: 2),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.star_rounded, size: 15, color: T.gold),
          Text('$stars/30', style: T.num(T.ink2, 13)),
        ]),
      ]),
    );
  }
}
