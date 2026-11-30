import 'package:flutter/material.dart';

import '../data/achievements.dart';
import '../data/catalog.dart';
import '../data/challenges.dart';
import '../data/economy.dart';
import '../data/player_data.dart';
import '../game/engine/avatar_model.dart';
import '../game/engine/level_data.dart';
import '../services/audio_service.dart';
import '../services/level_repository.dart';
import '../services/save_store.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

enum PurchaseResult { ok, insufficient, locked, owned }

/// Toast-worthy moment (achievement, level-up) shown by the shell.
class Celebration {
  final String title;
  final String subtitle;
  final IconData icon;
  Celebration(this.title, this.subtitle, this.icon);
}

/// Player progress, economy, inventory, missions and settings. All game
/// rules that touch persistent state live here so they are testable and
/// every reward is granted exactly once.
class AppState extends ChangeNotifier {
  final SaveStore store;
  final LevelRepository repo;
  final AudioService audio;
  DateTime Function() clock;

  PlayerData data = PlayerData.fresh();
  bool ready = false;
  String? loadError;
  final List<Celebration> celebrations = [];

  AppState({SaveStore? store, LevelRepository? repo, AudioService? audio, DateTime Function()? clock})
      : store = store ?? SaveStore(),
        repo = repo ?? LevelRepository(),
        audio = audio ?? AudioService.instance,
        clock = clock ?? DateTime.now;

  /// Loads save + level index. [onProgress] reports 0..1 for the splash bar.
  Future<void> init({void Function(double)? onProgress, bool withAudio = true}) async {
    try {
      onProgress?.call(0.1);
      data = await store.load();
      onProgress?.call(0.35);
      await repo.loadIndex();
      onProgress?.call(0.6);
      if (withAudio) await audio.init();
      onProgress?.call(0.85);
      _applyAudio();
      refreshDaily();
      ready = true;
      loadError = null;
      onProgress?.call(1);
    } catch (e) {
      loadError = '$e';
    }
    notifyListeners();
  }

  Future<void> _save() => store.save(data);

  void _changed() {
    notifyListeners();
    _save();
  }

  // ------------------------------------------------------------------ getters
  int get coins => data.coins;
  int get playerLevel => data.playerLevel;
  AvatarLook get look => data.look;
  GameSettings get settings => data.settings;
  String get today => Challenges.dayKey(clock());

  (int, int, int) get levelProgress => Economy.levelFromXp(data.xp);

  // ------------------------------------------------------------- unlocking
  bool isWorldUnlocked(int world) {
    if (world <= 1) return true;
    final boss = repo.levels.where((l) => l.world == world - 1 && l.boss);
    final bossDone = boss.isEmpty || boss.every((b) => data.recordOrNull(b.id)?.completed == true);
    return bossDone && data.starsInWorld(world - 1) >= worldStarRequirement(world);
  }

  int worldStarRequirement(int world) => world <= 1 ? 0 : 12;

  bool isLevelUnlocked(LevelMeta m) {
    if (!isWorldUnlocked(m.world)) return false;
    if (m.number == 1) return true;
    final prev = repo.byNumber(m.number - 1);
    if (prev == null) return true;
    if (prev.world != m.world) return true; // first level of an unlocked world
    return data.recordOrNull(prev.id)?.completed == true;
  }

  /// Next level the player should play (first unlocked, not completed).
  LevelMeta? get nextUp {
    LevelMeta? last;
    for (final l in repo.levels) {
      if (!isLevelUnlocked(l)) break;
      last = l;
      if (data.recordOrNull(l.id)?.completed != true) return l;
    }
    return last ?? (repo.levels.isEmpty ? null : repo.levels.first);
  }

  // ------------------------------------------------------------- rewards
  int _grantXp(int amount) {
    final before = data.playerLevel;
    data.xp += amount;
    final after = data.playerLevel;
    if (after > before) {
      final bonus = (after - before) * Economy.levelUpCoins;
      _credit(bonus, 'level-up:$after');
      celebrations.add(Celebration('Level $after!', '+$bonus coins · new items may be unlocked', Icons.trending_up_rounded));
      return bonus;
    }
    return 0;
  }

  void _credit(int amount, String source) {
    if (amount == 0) return;
    data.coins += amount;
    if (amount > 0) data.stats.lifetimeCoins += amount;
    data.ledger.add(RewardTransaction('${source}#${clock().microsecondsSinceEpoch}', source, amount, clock().millisecondsSinceEpoch));
    if (data.ledger.length > 80) data.ledger.removeRange(0, data.ledger.length - 80);
  }

  /// Applies a finished run exactly once (keyed by run id).
  RewardSummary processRun(RunResult r) {
    final meta = r.meta;
    if (data.processedRuns.contains(r.runId)) {
      final rec = data.record(meta.id);
      return RewardSummary(
        medal: rec.medal,
        stars: rec.stars,
        baseCoins: 0,
        pickupCoins: 0,
        gemCoins: 0,
        medalBonus: 0,
        xp: 0,
        newBest: false,
        previousBest: rec.bestTime,
        firstClear: false,
        levelBefore: data.playerLevel,
        levelAfter: data.playerLevel,
        levelUpCoins: 0,
        achievements: const [],
        challengesCompleted: const [],
        worldUnlocked: false,
        duplicate: true,
      );
    }
    final rec = data.record(meta.id);
    final nextWorldBefore = isWorldUnlocked(meta.world + 1);
    final firstClear = !rec.completed;
    final medal = Economy.medalFor(r.time, meta);
    final prevBest = rec.bestTime;
    final newBest = prevBest == null || r.time < prevBest;

    final base = Economy.completeCoins[meta.world] ?? 50;
    final pickup = r.coins * Economy.coinPickupValue;
    final gem = r.gem ? Economy.gemCoins : 0;
    final medalBonus = medal == Medal.gold ? Economy.goldBonusCoins : 0;
    final xp = (Economy.completeXp[meta.world] ?? 40) + (Economy.medalXp[medal] ?? 0) + (firstClear ? Economy.firstClearXp : 0);

    rec.completed = true;
    rec.completions++;
    if (newBest) rec.bestTime = r.time;
    if (medal.index > rec.medal.index) rec.medal = medal;
    rec.gem = rec.gem || r.gem;
    rec.noFall = rec.noFall || r.deaths == 0;
    if (r.coins > rec.bestCoins) rec.bestCoins = r.coins;

    data.stats.runsCompleted++;
    if (r.deaths == 0) data.stats.noFallRuns++;
    data.stats.coinsPicked += r.coins;

    _credit(base + pickup + gem + medalBonus, 'run:${r.runId}');
    final levelBefore = data.playerLevel;
    final levelUpCoins = _grantXp(xp);

    final completedMissions = <String>[];
    void bump(ChallengeMetric m, int by) {
      if (by <= 0) return;
      for (final c in data.daily) {
        if (c.template.metric != m || c.claimed) continue;
        final was = c.complete;
        c.progress += by;
        if (!was && c.complete) completedMissions.add(c.template.title);
      }
    }

    bump(ChallengeMetric.levelsCompleted, 1);
    bump(ChallengeMetric.coins, r.coins);
    if (r.deaths == 0) bump(ChallengeMetric.noFallFinish, 1);
    if (medal == Medal.gold) bump(ChallengeMetric.goldMedals, 1);
    if (r.time <= meta.silver) bump(ChallengeMetric.beatSilver, 1);
    if (r.gem) bump(ChallengeMetric.gems, 1);

    final achievements = checkAchievements(notify: false);
    data.processedRuns.add(r.runId);
    if (data.processedRuns.length > 40) data.processedRuns.removeRange(0, data.processedRuns.length - 40);
    final worldUnlocked = !nextWorldBefore && isWorldUnlocked(meta.world + 1) && meta.world < LevelRepository.worlds.length;
    _changed();
    return RewardSummary(
      medal: medal,
      stars: Economy.starsFor(medal),
      baseCoins: base,
      pickupCoins: pickup,
      gemCoins: gem,
      medalBonus: medalBonus,
      xp: xp,
      newBest: newBest,
      previousBest: prevBest,
      firstClear: firstClear,
      levelBefore: levelBefore,
      levelAfter: data.playerLevel,
      levelUpCoins: levelUpCoins,
      achievements: achievements,
      challengesCompleted: completedMissions,
      worldUnlocked: worldUnlocked,
    );
  }

  /// Stats from any run (completed or abandoned): jumps, falls, play time.
  void recordPlayStats({required int jumps, required int falls, required double seconds, required int checkpoints}) {
    data.stats.jumps += jumps;
    data.stats.falls += falls;
    data.stats.playSeconds += seconds;
    data.stats.checkpoints += checkpoints;
    for (final c in data.daily) {
      if (c.claimed) continue;
      if (c.template.metric == ChallengeMetric.jumps) c.progress += jumps;
      if (c.template.metric == ChallengeMetric.checkpoints) c.progress += checkpoints;
    }
    checkAchievements(notify: false);
    _changed();
  }

  /// Grants newly earned achievements (each once). Returns their titles.
  List<String> checkAchievements({bool notify = true}) {
    final out = <String>[];
    for (final a in Achievements.all) {
      if (data.achievements.contains(a.id)) continue;
      if (a.progress(data) >= a.target) {
        data.achievements.add(a.id);
        _credit(a.coins, 'achievement:${a.id}');
        _grantXp(a.xp);
        out.add(a.title);
        celebrations.add(Celebration('Achievement: ${a.title}', '+${a.coins} coins · +${a.xp} XP', Icons.emoji_events_rounded));
      }
    }
    if (notify && out.isNotEmpty) _changed();
    return out;
  }

  Celebration? takeCelebration() => celebrations.isEmpty ? null : celebrations.removeAt(0);

  /// Re-notify listeners (e.g. so the hub shows queued celebrations after a level).
  void poke() => notifyListeners();

  // ------------------------------------------------------------- shop
  bool owns(String id) => data.owned.contains(id);

  bool isEquipped(CosmeticItem i) => switch (i.category) {
        CosmeticCategory.skin => look.skin == i.id,
        CosmeticCategory.hat => look.hat == i.id,
        CosmeticCategory.face => look.face == i.id,
        CosmeticCategory.trail => look.trail == i.id,
        CosmeticCategory.emote => look.emote == i.id,
      };

  bool isLocked(CosmeticItem i) => !owns(i.id) && i.requiredLevel > playerLevel;

  PurchaseResult purchase(CosmeticItem item) {
    if (owns(item.id)) return PurchaseResult.owned;
    if (isLocked(item)) return PurchaseResult.locked;
    if (data.coins < item.price) return PurchaseResult.insufficient;
    final tx = 'buy:${item.id}';
    if (data.claimedIds.contains(tx)) {
      data.owned.add(item.id);
      _changed();
      return PurchaseResult.owned;
    }
    data.claimedIds.add(tx);
    data.coins -= item.price;
    data.ledger.add(RewardTransaction('$tx#${clock().microsecondsSinceEpoch}', tx, -item.price, clock().millisecondsSinceEpoch));
    data.owned.add(item.id);
    checkAchievements(notify: false);
    _changed();
    return PurchaseResult.ok;
  }

  void equip(CosmeticItem item) {
    if (!owns(item.id)) return;
    data.look = switch (item.category) {
      CosmeticCategory.skin => look.copyWith(skin: item.id),
      CosmeticCategory.hat => look.copyWith(hat: item.id),
      CosmeticCategory.face => look.copyWith(face: item.id),
      CosmeticCategory.trail => look.copyWith(trail: item.id),
      CosmeticCategory.emote => look.copyWith(emote: item.id),
    };
    _changed();
  }

  void setBodyColor(int c) {
    data.look = look.copyWith(bodyColor: c);
    _changed();
  }

  void setDisplayName(String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    data.displayName = n.length > 16 ? n.substring(0, 16) : n;
    _changed();
  }

  // ------------------------------------------------------------- daily
  /// Rotates missions at local midnight, keeping finished-but-unclaimed ones.
  void refreshDaily() {
    final day = today;
    if (data.dailyDay == day && data.daily.isNotEmpty) return;
    final keep = data.daily.where((c) => c.complete && !c.claimed && c.day != day).toList();
    data.daily = [
      ...keep,
      for (final t in Challenges.forDay(day)) DailyChallenge(day: day, templateId: t.id),
    ];
    data.dailyDay = day;
    _save();
  }

  int get claimableMissions => data.daily.where((c) => c.complete && !c.claimed).length;

  /// Claims a finished mission once. Returns the coins granted (0 if not allowed).
  int claimChallenge(DailyChallenge c) {
    if (!c.complete || c.claimed) return 0;
    final tx = 'mission:${c.uid}';
    if (data.claimedIds.contains(tx)) {
      c.claimed = true;
      _changed();
      return 0;
    }
    data.claimedIds.add(tx);
    c.claimed = true;
    _credit(c.template.reward, tx);
    data.stats.missionsClaimed++;
    _grantXp(20);
    checkAchievements(notify: false);
    _trimClaimed();
    _changed();
    return c.template.reward;
  }

  bool get canClaimDailyReward => data.lastDailyRewardDay != today;
  int get dailyRewardAmount => Economy.dailyRewards[data.dailyRewardIndex % Economy.dailyRewards.length];
  int get dailyRewardDay => data.dailyRewardIndex % Economy.dailyRewards.length + 1;

  int claimDailyReward() {
    if (!canClaimDailyReward) return 0;
    final tx = 'daily:$today';
    if (data.claimedIds.contains(tx)) {
      data.lastDailyRewardDay = today;
      _changed();
      return 0;
    }
    final amount = dailyRewardAmount;
    data.claimedIds.add(tx);
    data.lastDailyRewardDay = today;
    data.dailyRewardIndex++;
    data.stats.dailyClaims++;
    _credit(amount, tx);
    checkAchievements(notify: false);
    _trimClaimed();
    _changed();
    return amount;
  }

  void _trimClaimed() {
    // Purchases are permanent; daily/mission ids only matter for a few days.
    if (data.claimedIds.length < 400) return;
    final keep = data.claimedIds.where((id) => id.startsWith('buy:')).toSet();
    final recent = data.claimedIds.where((id) => !id.startsWith('buy:')).toList();
    data.claimedIds
      ..clear()
      ..addAll(keep)
      ..addAll(recent.sublist(recent.length - 200));
  }

  // ------------------------------------------------------------- settings
  void updateSettings(void Function(GameSettings s) fn) {
    fn(data.settings);
    _applyAudio();
    _changed();
  }

  void _applyAudio() {
    final s = data.settings;
    audio.apply(music: s.musicVolume, sfx: s.sfxVolume, vibrate: s.vibration);
  }

  void completeOnboarding() {
    data.onboardingDone = true;
    _changed();
  }

  Future<void> resetProgress() async {
    final settings = data.settings;
    data = PlayerData.fresh()
      ..settings = settings
      ..onboardingDone = true;
    refreshDaily();
    _changed();
  }
}
