import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mega_obby/data/achievements.dart';
import 'package:mega_obby/data/catalog.dart';
import 'package:mega_obby/data/challenges.dart';
import 'package:mega_obby/data/economy.dart';
import 'package:mega_obby/data/player_data.dart';
import 'package:mega_obby/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> freshState({DateTime? now}) async {
  SharedPreferences.setMockInitialValues({});
  final app = AppState(clock: () => now ?? DateTime(2026, 10, 12, 9));
  await app.init(withAudio: false);
  expect(app.ready, isTrue, reason: app.loadError);
  return app;
}

RunResult runOf(AppState app, String id, {double time = 40, int deaths = 0, int coins = 10, bool gem = false, String? runId}) {
  final meta = app.repo.byId(id)!;
  return RunResult(runId: runId ?? 'run-$id-$time-$deaths', meta: meta, time: time, deaths: deaths, coins: coins, gem: gem, checkpoints: 1, jumps: 20);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('medals and stars follow the level thresholds', () async {
    final app = await freshState();
    final m = app.repo.byId('1-1')!;
    expect(Economy.medalFor(m.gold.toDouble(), m), Medal.gold);
    expect(Economy.medalFor(m.gold + 0.5, m), Medal.silver);
    expect(Economy.medalFor(m.silver + 0.5, m), Medal.bronze);
    expect(Economy.starsFor(Medal.gold), 3);
  });

  test('XP curve levels up and carries remainder', () {
    expect(Economy.levelFromXp(0), (1, 0, 100));
    expect(Economy.levelFromXp(100), (2, 0, 160));
    expect(Economy.levelFromXp(130), (2, 30, 160));
  });

  test('a run pays the configured rewards exactly once', () async {
    final app = await freshState();
    final start = app.coins;
    final meta = app.repo.byId('1-1')!;
    final r = runOf(app, '1-1', time: meta.gold - 1.0, coins: 12, gem: true);
    final s = app.processRun(r);
    expect(s.medal, Medal.gold);
    expect(s.baseCoins, 50);
    expect(s.pickupCoins, 12);
    expect(s.gemCoins, 10);
    expect(s.medalBonus, 25);
    expect(s.firstClear, isTrue);
    expect(s.achievements, contains('First Steps'));
    final achievementCoins = Achievements.byId['first_steps']!.coins;
    expect(app.coins, start + s.totalCoins + achievementCoins);
    // Same run id again (double tap / repeated state transition) pays nothing.
    final again = app.processRun(r);
    expect(again.duplicate, isTrue);
    expect(again.totalCoins, 0);
    expect(app.coins, start + s.totalCoins + achievementCoins);
    expect(app.data.record('1-1').completions, 1);
  });

  test('replays keep the best time and best medal', () async {
    final app = await freshState();
    final meta = app.repo.byId('1-1')!;
    app.processRun(runOf(app, '1-1', time: meta.gold - 2.0));
    final slow = app.processRun(runOf(app, '1-1', time: meta.silver + 20.0));
    expect(slow.newBest, isFalse);
    final rec = app.data.record('1-1');
    expect(rec.medal, Medal.gold);
    expect(rec.bestTime, meta.gold - 2.0);
    expect(rec.completions, 2);
  });

  test('levels unlock in order and worlds need the boss + stars', () async {
    final app = await freshState();
    final l1 = app.repo.byId('1-1')!, l2 = app.repo.byId('1-2')!, w2 = app.repo.byId('2-1')!;
    expect(app.isLevelUnlocked(l1), isTrue);
    expect(app.isLevelUnlocked(l2), isFalse);
    app.processRun(runOf(app, '1-1'));
    expect(app.isLevelUnlocked(l2), isTrue);
    expect(app.isWorldUnlocked(2), isFalse);
    for (var i = 1; i <= 10; i++) {
      final m = app.repo.byId('1-$i')!;
      app.processRun(runOf(app, '1-$i', time: m.silver - 1.0, runId: 'w1-$i'));
    }
    expect(app.data.starsInWorld(1), 20);
    expect(app.isWorldUnlocked(2), isTrue);
    expect(app.isLevelUnlocked(w2), isTrue);
  });

  test('purchases charge once, respect level locks and persist ownership', () async {
    final app = await freshState();
    app.data.coins = 1000;
    final cap = Catalog.byId['hat_cap']!;
    expect(app.purchase(cap), PurchaseResult.ok);
    expect(app.coins, 1000 - cap.price);
    expect(app.purchase(cap), PurchaseResult.owned);
    expect(app.coins, 1000 - cap.price);
    final crown = Catalog.byId['hat_crown']!;
    expect(app.purchase(crown), PurchaseResult.locked);
    app.data.coins = 10;
    expect(app.purchase(Catalog.byId['skin_robot']!), PurchaseResult.insufficient);
    // Round-trip through JSON (what the save store writes).
    final restored = PlayerData.fromJson(jsonDecode(jsonEncode(app.data.toJson())) as Map<String, dynamic>);
    expect(restored.owned.contains('hat_cap'), isTrue);
    expect(restored.coins, 10);
  });

  test('equipping only works for owned items', () async {
    final app = await freshState();
    app.equip(Catalog.byId['skin_dino']!);
    expect(app.look.skin, 'skin_classic');
    app.data.coins = 5000;
    app.data.xp = 100000;
    expect(app.purchase(Catalog.byId['skin_dino']!), PurchaseResult.ok);
    app.equip(Catalog.byId['skin_dino']!);
    expect(app.look.skin, 'skin_dino');
  });

  test('daily missions rotate per day, progress from runs and claim once', () async {
    final day = DateTime(2026, 10, 12, 9);
    final app = await freshState(now: day);
    expect(app.data.daily.length, 3);
    final ids = app.data.daily.map((c) => c.templateId).toList();
    app.refreshDaily();
    expect(app.data.daily.map((c) => c.templateId).toList(), ids, reason: 'same day keeps missions');
    // Force-complete the first mission and claim it twice.
    final c = app.data.daily.first;
    c.progress = c.template.target;
    final before = app.coins;
    final got = app.claimChallenge(c);
    expect(got, c.template.reward);
    expect(app.claimChallenge(c), 0);
    expect(app.coins, greaterThanOrEqualTo(before + got));
    // Next day: new missions, unclaimed finished ones are kept.
    final c2 = app.data.daily[1];
    c2.progress = c2.template.target;
    app.clock = () => DateTime(2026, 10, 13, 8);
    app.refreshDaily();
    expect(app.data.daily.any((x) => x.uid == c2.uid), isTrue);
    expect(app.data.daily.where((x) => x.day == '20261013').length, 3);
    expect(Challenges.forDay('20261013').length, 3);
  });

  test('daily login reward can be claimed once per day and never resets', () async {
    final app = await freshState();
    expect(app.canClaimDailyReward, isTrue);
    final a = app.claimDailyReward();
    expect(a, Economy.dailyRewards[0]);
    expect(app.claimDailyReward(), 0);
    app.clock = () => DateTime(2026, 10, 20, 8); // skipped several days
    expect(app.canClaimDailyReward, isTrue);
    expect(app.claimDailyReward(), Economy.dailyRewards[1]);
  });

  test('achievements are granted once', () async {
    final app = await freshState();
    app.processRun(runOf(app, '1-1'));
    expect(app.data.achievements.contains('first_steps'), isTrue);
    final coins = app.coins;
    app.checkAchievements();
    expect(app.coins, coins);
  });

  test('old saves migrate without losing progress', () {
    final v1 = {
      'v': 1,
      'coins': 321,
      'best': {'1-1': 33.5, '1-2': 51.0},
      'owned': ['hat_cap', 'not_a_real_item'],
      'look': {'hat': 'hat_cap', 'skin': 'skin_robot'},
    };
    final d = PlayerData.fromJson(v1);
    expect(d.coins, 321);
    expect(d.record('1-1').completed, isTrue);
    expect(d.record('1-1').bestTime, 33.5);
    expect(d.owned.contains('hat_cap'), isTrue);
    expect(d.owned.contains('not_a_real_item'), isFalse);
    expect(d.look.hat, 'hat_cap');
    expect(d.look.skin, 'skin_classic', reason: 'unowned equipped items fall back');
    expect(d.toJson()['v'], PlayerData.currentVersion);
  });

  test('corrupt save falls back to the backup', () async {
    final good = PlayerData.fresh()..coins = 777;
    SharedPreferences.setMockInitialValues({
      'mega_obby.save': '{not json',
      'mega_obby.save.backup': jsonEncode(good.toJson()),
    });
    final app = AppState(clock: () => DateTime(2026, 10, 12));
    await app.init(withAudio: false);
    expect(app.coins, 777);
  });
}
