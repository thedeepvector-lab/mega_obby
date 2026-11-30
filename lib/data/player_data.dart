import '../game/engine/avatar_model.dart';
import 'catalog.dart';
import 'challenges.dart';
import 'economy.dart';

typedef Json = Map<String, dynamic>;

int _i(dynamic v, [int f = 0]) => v is num ? v.toInt() : f;
double _d(dynamic v, [double f = 0]) => v is num ? v.toDouble() : f;
bool _b(dynamic v, [bool f = false]) => v is bool ? v : f;
double _cd(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);
int _ci(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

class LevelRecord {
  bool completed;
  double? bestTime;
  Medal medal;
  int completions;
  bool gem;
  bool noFall;
  int bestCoins;

  LevelRecord({this.completed = false, this.bestTime, this.medal = Medal.none, this.completions = 0, this.gem = false, this.noFall = false, this.bestCoins = 0});

  int get stars => Economy.starsFor(medal);

  Json toJson() => {
        'done': completed,
        if (bestTime != null) 'best': bestTime,
        'medal': medal.name,
        'n': completions,
        'gem': gem,
        'nofall': noFall,
        'coins': bestCoins,
      };

  factory LevelRecord.fromJson(Json j) => LevelRecord(
        completed: _b(j['done']),
        bestTime: j['best'] is num ? (j['best'] as num).toDouble() : null,
        medal: medalFromName(j['medal'] as String?),
        completions: _i(j['n']),
        gem: _b(j['gem']),
        noFall: _b(j['nofall']),
        bestCoins: _i(j['coins']),
      );
}

class GameSettings {
  double musicVolume;
  double sfxVolume;
  bool vibration;
  bool highGraphics;
  bool smooth60;
  double cameraSensitivity;
  bool autoCamera;
  double controlScale;
  bool leftHanded;
  bool hazardPatterns;
  bool reduceMotion;
  bool showHints;

  GameSettings({
    this.musicVolume = 0.6,
    this.sfxVolume = 0.9,
    this.vibration = true,
    this.highGraphics = true,
    this.smooth60 = true,
    this.cameraSensitivity = 1.0,
    this.autoCamera = true,
    this.controlScale = 1.0,
    this.leftHanded = false,
    this.hazardPatterns = true,
    this.reduceMotion = false,
    this.showHints = true,
  });

  Json toJson() => {
        'music': musicVolume,
        'sfx': sfxVolume,
        'vib': vibration,
        'hq': highGraphics,
        'fps60': smooth60,
        'camSens': cameraSensitivity,
        'autoCam': autoCamera,
        'ctrl': controlScale,
        'left': leftHanded,
        'hazard': hazardPatterns,
        'reduceMotion': reduceMotion,
        'hints': showHints,
      };

  factory GameSettings.fromJson(Json j) => GameSettings(
        musicVolume: _cd(_d(j['music'], 0.6), 0, 1),
        sfxVolume: _cd(_d(j['sfx'], 0.9), 0, 1),
        vibration: _b(j['vib'], true),
        highGraphics: _b(j['hq'], true),
        smooth60: _b(j['fps60'], true),
        cameraSensitivity: _cd(_d(j['camSens'], 1), 0.4, 2.5),
        autoCamera: _b(j['autoCam'], true),
        controlScale: _cd(_d(j['ctrl'], 1), 0.75, 1.4),
        leftHanded: _b(j['left']),
        hazardPatterns: _b(j['hazard'], true),
        reduceMotion: _b(j['reduceMotion']),
        showHints: _b(j['hints'], true),
      );
}

class PlayerStats {
  int jumps;
  int falls;
  int coinsPicked;
  int lifetimeCoins;
  double playSeconds;
  int runsCompleted;
  int noFallRuns;
  int dailyClaims;
  int missionsClaimed;
  int checkpoints;

  PlayerStats({
    this.jumps = 0,
    this.falls = 0,
    this.coinsPicked = 0,
    this.lifetimeCoins = 0,
    this.playSeconds = 0,
    this.runsCompleted = 0,
    this.noFallRuns = 0,
    this.dailyClaims = 0,
    this.missionsClaimed = 0,
    this.checkpoints = 0,
  });

  Json toJson() => {
        'jumps': jumps,
        'falls': falls,
        'picked': coinsPicked,
        'lifeCoins': lifetimeCoins,
        'play': playSeconds,
        'runs': runsCompleted,
        'noFall': noFallRuns,
        'daily': dailyClaims,
        'missions': missionsClaimed,
        'cps': checkpoints,
      };

  factory PlayerStats.fromJson(Json j) => PlayerStats(
        jumps: _i(j['jumps']),
        falls: _i(j['falls']),
        coinsPicked: _i(j['picked']),
        lifetimeCoins: _i(j['lifeCoins']),
        playSeconds: _d(j['play']),
        runsCompleted: _i(j['runs']),
        noFallRuns: _i(j['noFall']),
        dailyClaims: _i(j['daily']),
        missionsClaimed: _i(j['missions']),
        checkpoints: _i(j['cps']),
      );
}

/// Ledger entry for every coin grant or spend. Unique ids make claims idempotent.
class RewardTransaction {
  final String id;
  final String source;
  final int amount;
  final int ts;
  const RewardTransaction(this.id, this.source, this.amount, this.ts);

  Json toJson() => {'id': id, 'src': source, 'amt': amount, 'ts': ts};
  factory RewardTransaction.fromJson(Json j) => RewardTransaction(j['id'] as String? ?? '', j['src'] as String? ?? '', _i(j['amt']), _i(j['ts']));
}

/// Everything saved on the device. Version-stamped for migrations.
class PlayerData {
  static const int currentVersion = 2;

  String displayName;
  int coins;
  int xp;
  final Map<String, LevelRecord> levels;
  final Set<String> owned;
  AvatarLook look;
  GameSettings settings;
  PlayerStats stats;
  String dailyDay;
  List<DailyChallenge> daily;
  int dailyRewardIndex;
  String lastDailyRewardDay;
  final Set<String> achievements;
  final List<String> processedRuns;
  final Set<String> claimedIds;
  final List<RewardTransaction> ledger;
  bool onboardingDone;

  PlayerData({
    this.displayName = 'Player',
    this.coins = 0,
    this.xp = 0,
    Map<String, LevelRecord>? levels,
    Set<String>? owned,
    this.look = const AvatarLook(),
    GameSettings? settings,
    PlayerStats? stats,
    this.dailyDay = '',
    List<DailyChallenge>? daily,
    this.dailyRewardIndex = 0,
    this.lastDailyRewardDay = '',
    Set<String>? achievements,
    List<String>? processedRuns,
    Set<String>? claimedIds,
    List<RewardTransaction>? ledger,
    this.onboardingDone = false,
  })  : levels = levels ?? {},
        owned = owned ?? Catalog.starterIds,
        settings = settings ?? GameSettings(),
        stats = stats ?? PlayerStats(),
        daily = daily ?? [],
        achievements = achievements ?? {},
        processedRuns = processedRuns ?? [],
        claimedIds = claimedIds ?? {},
        ledger = ledger ?? [];

  factory PlayerData.fresh() => PlayerData(coins: 100);

  LevelRecord record(String id) => levels.putIfAbsent(id, () => LevelRecord());
  LevelRecord? recordOrNull(String id) => levels[id];

  int get completedCount => levels.values.where((r) => r.completed).length;
  int get goldCount => levels.values.where((r) => r.medal == Medal.gold).length;
  int get gemCount => levels.values.where((r) => r.gem).length;
  int get totalStars => levels.values.fold(0, (s, r) => s + r.stars);
  int starsInWorld(int w) => levels.entries.where((e) => e.key.startsWith('$w-')).fold(0, (s, e) => s + e.value.stars);

  int get playerLevel => Economy.levelFromXp(xp).$1;

  Json toJson() => {
        'v': currentVersion,
        'name': displayName,
        'coins': coins,
        'xp': xp,
        'levels': {for (final e in levels.entries) e.key: e.value.toJson()},
        'owned': owned.toList(),
        'look': {
          'skin': look.skin,
          'hat': look.hat,
          'face': look.face,
          'trail': look.trail,
          'emote': look.emote,
          'body': look.bodyColor,
        },
        'settings': settings.toJson(),
        'stats': stats.toJson(),
        'dailyDay': dailyDay,
        'daily': [for (final d in daily) d.toJson()],
        'dailyRewardIndex': dailyRewardIndex,
        'lastDailyReward': lastDailyRewardDay,
        'achievements': achievements.toList(),
        'runs': processedRuns,
        'claimed': claimedIds.toList(),
        'ledger': [for (final t in ledger) t.toJson()],
        'onboarded': onboardingDone,
      };

  factory PlayerData.fromJson(Json raw) {
    final j = migrate(raw);
    final look = (j['look'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    const def = AvatarLook();
    final owned = <String>{...Catalog.starterIds, ...((j['owned'] as List?) ?? const []).whereType<String>().where(Catalog.byId.containsKey)};
    String eq(String key, String fallback) {
      final v = look[key];
      return v is String && owned.contains(v) ? v : fallback;
    }

    return PlayerData(
      displayName: (j['name'] as String?)?.trim().isNotEmpty == true ? (j['name'] as String).trim() : 'Player',
      coins: _ci(_i(j['coins']), 0, 1 << 30),
      xp: _ci(_i(j['xp']), 0, 1 << 30),
      levels: {
        for (final e in ((j['levels'] as Map?) ?? const {}).entries)
          if (e.key is String && e.value is Map) e.key as String: LevelRecord.fromJson((e.value as Map).cast<String, dynamic>()),
      },
      owned: owned,
      look: AvatarLook(
        skin: eq('skin', def.skin),
        hat: eq('hat', def.hat),
        face: eq('face', def.face),
        trail: eq('trail', def.trail),
        emote: eq('emote', def.emote),
        bodyColor: _i(look['body'], def.bodyColor),
      ),
      settings: GameSettings.fromJson(((j['settings'] as Map?) ?? const {}).cast<String, dynamic>()),
      stats: PlayerStats.fromJson(((j['stats'] as Map?) ?? const {}).cast<String, dynamic>()),
      dailyDay: j['dailyDay'] as String? ?? '',
      daily: [
        for (final d in (j['daily'] as List?) ?? const [])
          if (d is Map) DailyChallenge.fromJson(d.cast<String, dynamic>()),
      ],
      dailyRewardIndex: _i(j['dailyRewardIndex']),
      lastDailyRewardDay: j['lastDailyReward'] as String? ?? '',
      achievements: {...((j['achievements'] as List?) ?? const []).whereType<String>()},
      processedRuns: [...((j['runs'] as List?) ?? const []).whereType<String>()],
      claimedIds: {...((j['claimed'] as List?) ?? const []).whereType<String>()},
      ledger: [
        for (final t in (j['ledger'] as List?) ?? const [])
          if (t is Map) RewardTransaction.fromJson(t.cast<String, dynamic>()),
      ],
      onboardingDone: _b(j['onboarded']),
    );
  }

  /// Upgrades older save formats in place. Never deletes progress.
  static Json migrate(Json j) {
    final out = Map<String, dynamic>.from(j);
    var v = _i(out['v'], 1);
    if (v < 2) {
      // v1 stored a flat `best` map of level id -> seconds; fold it into records.
      final best = out.remove('best');
      if (best is Map) {
        final levels = Map<String, dynamic>.from((out['levels'] as Map?) ?? const {});
        best.forEach((k, t) {
          if (k is String && t is num) {
            final rec = Map<String, dynamic>.from((levels[k] as Map?) ?? const {});
            rec['done'] = true;
            rec['best'] = t.toDouble();
            levels[k] = rec;
          }
        });
        out['levels'] = levels;
      }
      v = 2;
    }
    out['v'] = v;
    return out;
  }
}
