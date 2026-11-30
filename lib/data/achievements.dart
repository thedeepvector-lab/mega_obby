import 'player_data.dart';

class Achievement {
  final String id;
  final String title;
  final String description;
  final int coins;
  final int xp;
  final int target;
  final int Function(PlayerData d) progress;

  const Achievement(this.id, this.title, this.description, this.coins, this.xp, this.target, this.progress);
}

int _worldDone(PlayerData d, int world) => d.levels.entries.where((e) => e.key.startsWith('$world-') && e.value.completed).length;

/// One-time achievements. Each can be claimed exactly once (ids are stored).
class Achievements {
  static final List<Achievement> all = [
    Achievement('first_steps', 'First Steps', 'Complete your first level.', 50, 25, 1, (d) => d.completedCount),
    Achievement('sky_champion', 'Sky Champion', 'Complete every level in Sky Starter.', 150, 100, 10, (d) => _worldDone(d, 1)),
    Achievement('lava_survivor', 'Lava Survivor', 'Complete every level in Lava Rush.', 250, 150, 10, (d) => _worldDone(d, 2)),
    Achievement('neon_legend', 'Neon Legend', 'Complete every level in Neon Nexus.', 400, 250, 10, (d) => _worldDone(d, 3)),
    Achievement('gold_rush', 'Gold Rush', 'Earn 10 gold medals.', 150, 80, 10, (d) => d.goldCount),
    Achievement('perfectionist', 'Perfectionist', 'Earn gold on all 30 levels.', 1000, 500, 30, (d) => d.goldCount),
    Achievement('gem_hunter', 'Gem Hunter', 'Find 10 hidden gems.', 150, 80, 10, (d) => d.gemCount),
    Achievement('untouchable', 'Untouchable', 'Finish 10 runs without falling.', 150, 80, 10, (d) => d.stats.noFallRuns),
    Achievement('collector', 'Collector', 'Own 10 cosmetics.', 120, 60, 10, (d) => d.owned.length),
    Achievement('high_jumper', 'High Jumper', 'Jump 1,000 times.', 100, 60, 1000, (d) => d.stats.jumps),
    Achievement('coin_hoarder', 'Coin Hoarder', 'Earn 5,000 coins in total.', 200, 100, 5000, (d) => d.stats.lifetimeCoins),
    Achievement('dedicated', 'Dedicated', 'Claim 7 daily rewards.', 150, 80, 7, (d) => d.stats.dailyClaims),
    Achievement('marathon', 'Marathon', 'Play for 30 minutes.', 100, 60, 1800, (d) => d.stats.playSeconds.round()),
    Achievement('mission_master', 'Mission Master', 'Complete 15 daily missions.', 200, 100, 15, (d) => d.stats.missionsClaimed),
  ];

  static final Map<String, Achievement> byId = {for (final a in all) a.id: a};
}
