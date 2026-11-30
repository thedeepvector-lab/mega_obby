import 'dart:math' as math;

/// Things a daily mission can count.
enum ChallengeMetric { levelsCompleted, coins, noFallFinish, goldMedals, beatSilver, gems, checkpoints, jumps }

class ChallengeTemplate {
  final String id;
  final ChallengeMetric metric;
  final int target;
  final int reward;
  final String title;
  const ChallengeTemplate(this.id, this.metric, this.target, this.reward, this.title);
}

/// Local mission pool (PRD §7). Rotation is deterministic per calendar day so
/// a restart never rerolls missions.
class Challenges {
  static const List<ChallengeTemplate> pool = [
    ChallengeTemplate('complete3', ChallengeMetric.levelsCompleted, 3, 75, 'Complete 3 levels'),
    ChallengeTemplate('complete5', ChallengeMetric.levelsCompleted, 5, 120, 'Complete 5 levels'),
    ChallengeTemplate('coins25', ChallengeMetric.coins, 25, 50, 'Collect 25 coins'),
    ChallengeTemplate('coins60', ChallengeMetric.coins, 60, 100, 'Collect 60 coins'),
    ChallengeTemplate('nofall', ChallengeMetric.noFallFinish, 1, 100, 'Finish a level without falling'),
    ChallengeTemplate('gold2', ChallengeMetric.goldMedals, 2, 150, 'Earn 2 gold medals'),
    ChallengeTemplate('silver', ChallengeMetric.beatSilver, 1, 75, 'Beat a silver target time'),
    ChallengeTemplate('gem', ChallengeMetric.gems, 1, 80, 'Find a hidden gem'),
    ChallengeTemplate('cp5', ChallengeMetric.checkpoints, 5, 60, 'Activate 5 checkpoints'),
    ChallengeTemplate('jumps150', ChallengeMetric.jumps, 150, 60, 'Jump 150 times'),
  ];

  static final Map<String, ChallengeTemplate> byId = {for (final t in pool) t.id: t};

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  /// Three distinct missions for a day. Same day → same missions.
  static List<ChallengeTemplate> forDay(String key) {
    final seed = int.tryParse(key) ?? 0;
    final rng = math.Random(seed * 2654435761 % 4294967296);
    final ids = List<int>.generate(pool.length, (i) => i)..shuffle(rng);
    final picked = <ChallengeTemplate>[];
    final metrics = <ChallengeMetric>{};
    for (final i in ids) {
      final t = pool[i];
      if (metrics.contains(t.metric)) continue;
      metrics.add(t.metric);
      picked.add(t);
      if (picked.length == 3) break;
    }
    return picked;
  }
}

/// Persisted state of one mission instance.
class DailyChallenge {
  final String day;
  final String templateId;
  int progress;
  bool claimed;

  DailyChallenge({required this.day, required this.templateId, this.progress = 0, this.claimed = false});

  ChallengeTemplate get template => Challenges.byId[templateId] ?? Challenges.pool.first;
  String get uid => '$day:$templateId';
  bool get complete => progress >= template.target;
  double get fraction => math.min(1.0, math.max(0.0, progress / template.target));

  Map<String, dynamic> toJson() => {'day': day, 'id': templateId, 'p': progress, 'c': claimed};

  factory DailyChallenge.fromJson(Map<String, dynamic> j) => DailyChallenge(
        day: j['day'] as String? ?? '',
        templateId: j['id'] as String? ?? 'complete3',
        progress: (j['p'] as num?)?.toInt() ?? 0,
        claimed: j['c'] == true,
      );
}
