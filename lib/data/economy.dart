import '../game/engine/level_data.dart';

enum Medal { none, bronze, silver, gold }

Medal medalFromName(String? s) => Medal.values.firstWhere((m) => m.name == s, orElse: () => Medal.none);

/// Reward table (PRD §5 "initial reward balance"). Starting values, tuned by
/// measuring time-to-first-cosmetic in playtests.
class Economy {
  static const Map<int, int> completeCoins = {1: 50, 2: 75, 3: 100};
  static const Map<int, int> completeXp = {1: 40, 2: 60, 3: 80};
  static const int gemCoins = 10;
  static const int goldBonusCoins = 25;
  static const int coinPickupValue = 1;
  static const int firstClearXp = 50;
  static const Map<Medal, int> medalXp = {Medal.none: 0, Medal.bronze: 0, Medal.silver: 15, Medal.gold: 30};
  static const int levelUpCoins = 50;

  /// Daily login reward table (day 1..7, then repeats). Missing a day never
  /// resets progress — the next claim simply continues the cycle.
  static const List<int> dailyRewards = [50, 75, 100, 125, 150, 200, 300];

  static Medal medalFor(double seconds, LevelMeta meta) {
    if (seconds <= meta.gold) return Medal.gold;
    if (seconds <= meta.silver) return Medal.silver;
    return Medal.bronze;
  }

  static int starsFor(Medal m) => switch (m) {
        Medal.gold => 3,
        Medal.silver => 2,
        Medal.bronze => 1,
        Medal.none => 0,
      };

  /// XP needed to go from [level] to level + 1.
  static int xpToNext(int level) => 100 + 60 * (level - 1);

  /// (level, xp into level, xp needed for next) for a lifetime XP total.
  static (int, int, int) levelFromXp(int totalXp) {
    var level = 1;
    var rest = totalXp;
    while (rest >= xpToNext(level)) {
      rest -= xpToNext(level);
      level++;
    }
    return (level, rest, xpToNext(level));
  }
}

/// Outcome of one finished run, produced by the game session.
class RunResult {
  final String runId;
  final LevelMeta meta;
  final double time;
  final int deaths;
  final int coins;
  final bool gem;
  final int checkpoints;
  final int jumps;

  const RunResult({
    required this.runId,
    required this.meta,
    required this.time,
    required this.deaths,
    required this.coins,
    required this.gem,
    required this.checkpoints,
    required this.jumps,
  });
}

/// Everything granted for a run, shown on the results screen.
class RewardSummary {
  final Medal medal;
  final int stars;
  final int baseCoins;
  final int pickupCoins;
  final int gemCoins;
  final int medalBonus;
  final int xp;
  final bool newBest;
  final double? previousBest;
  final bool firstClear;
  final int levelBefore;
  final int levelAfter;
  final int levelUpCoins;
  final List<String> achievements;
  final List<String> challengesCompleted;
  final bool worldUnlocked;
  final bool duplicate;

  const RewardSummary({
    required this.medal,
    required this.stars,
    required this.baseCoins,
    required this.pickupCoins,
    required this.gemCoins,
    required this.medalBonus,
    required this.xp,
    required this.newBest,
    required this.previousBest,
    required this.firstClear,
    required this.levelBefore,
    required this.levelAfter,
    required this.levelUpCoins,
    required this.achievements,
    required this.challengesCompleted,
    required this.worldUnlocked,
    this.duplicate = false,
  });

  int get totalCoins => baseCoins + pickupCoins + gemCoins + medalBonus + levelUpCoins;
}
