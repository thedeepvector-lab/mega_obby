import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/level_repository.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'worlds/level_details_sheet.dart';

/// Local personal bests per level. Online rankings arrive with the backend
/// (PRD phase 4) and will use server-validated runs only.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  int _world = 1;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final levels = app.repo.inWorld(_world);
    final total = app.data.totalStars;
    final golds = app.data.goldCount;
    double sum = 0;
    var allDone = levels.isNotEmpty;
    for (final l in levels) {
      final b = app.data.recordOrNull(l.id)?.bestTime;
      if (b == null) {
        allDone = false;
      } else {
        sum += b;
      }
    }
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Row(children: [
            Text('RANKS', style: T.h1().copyWith(shadows: T.textOutline)),
            const Spacer(),
            StatPill(leading: const Icon(Icons.star_rounded, color: T.gold, size: 30), value: '$total/90'),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            Expanded(child: _Summary(icon: Icons.workspace_premium_rounded, color: T.gold, label: 'GOLD MEDALS', value: '$golds/30')),
            const SizedBox(width: 8),
            Expanded(child: _Summary(icon: Icons.diamond_rounded, color: T.gem, label: 'GEMS', value: '${app.data.gemCount}/30')),
            const SizedBox(width: 8),
            Expanded(
              child: _Summary(icon: Icons.timer_rounded, color: T.sky, label: 'WORLD $_world TOTAL', value: allDone ? formatTime(sum) : '--:--'),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            for (final w in LevelRepository.worlds)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => setState(() => _world = w.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _world == w.id ? T.navy : Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(w.name, textAlign: TextAlign.center, style: T.num(_world == w.id ? Colors.white : T.ink, 14)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: const BoxDecoration(color: T.cardAlt, borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusLg))),
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
              Panel(
                color: T.skyLight,
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Icon(Icons.wifi_off_rounded, color: T.skyDeep),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Personal bests are stored on this device. Global and friends rankings are coming in a future update.',
                        style: T.bodyStyle(T.skyDeep, 13, FontWeight.w600)),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              for (final l in levels)
                Builder(builder: (context) {
                  final rec = app.data.recordOrNull(l.id);
                  final unlocked = app.isLevelUnlocked(l);
                  final devTarget = l.gold * 0.8;
                  final beatDev = rec?.bestTime != null && rec!.bestTime! <= devTarget;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      onTap: () => showLevelDetails(context, l),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(children: [
                        SizedBox(width: 44, child: Text(l.id, style: T.num(unlocked ? T.sky : T.muted, 17))),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(l.name, style: T.bodyStyle(T.ink, 14.5, FontWeight.w700)),
                            Text('Dev target ${formatTime(devTarget)}${beatDev ? '  ·  BEATEN!' : ''}',
                                style: T.bodyStyle(beatDev ? T.green : T.muted, 12, FontWeight.w600)),
                          ]),
                        ),
                        if (rec?.gem == true) const Padding(padding: EdgeInsets.only(right: 6), child: GemIcon(size: 18)),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(formatTime(rec?.bestTime), style: T.num(rec?.bestTime == null ? T.muted : T.ink, 16)),
                          StarRow(stars: rec?.stars ?? 0, size: 15),
                        ]),
                        const SizedBox(width: 8),
                        if (!unlocked) const Icon(Icons.lock_rounded, color: T.muted, size: 18) else MedalBadge(stars: rec?.stars ?? 0, size: 26),
                      ]),
                    ),
                  );
                }),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Summary extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  const _Summary({required this.icon, required this.color, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        child: Column(children: [
          Icon(icon, color: color, size: 24),
          FittedBox(child: Text(label, style: T.label().copyWith(fontSize: 10.5))),
          FittedBox(child: Text(value, style: T.num(T.ink, 17))),
        ]),
      );
}
