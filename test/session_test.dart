import 'package:flutter_test/flutter_test.dart';
import 'package:mega_obby/game/engine/world.dart';
import 'package:mega_obby/game/session/game_session.dart';
import 'package:mega_obby/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(AppState, GameSession)> start(String id) async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState(clock: () => DateTime(2026, 10, 12, 9));
    await app.init(withAudio: false);
    final s = GameSession(meta: app.repo.byId(id)!, app: app);
    await s.load();
    return (app, s);
  }

  void tickFor(GameSession s, double seconds) {
    for (var t = 0.0; t < seconds; t += 1 / 60) {
      s.tick(1 / 60);
    }
  }

  test('state machine: ready → playing → paused → playing', () async {
    final (_, s) = await start('1-1');
    expect(s.state, SessionState.ready);
    s.joyY = -1; // input is ignored during the countdown
    tickFor(s, 1);
    expect(s.state, SessionState.ready);
    expect(s.world!.player.speedXZ, lessThan(0.01));
    tickFor(s, 2.2);
    expect(s.state, SessionState.playing);
    s.pause();
    expect(s.state, SessionState.paused);
    final t = s.runTime;
    final pos = s.world!.player.pos.copy();
    tickFor(s, 1);
    expect(s.runTime, t, reason: 'timer stops while paused');
    expect(s.world!.player.pos.distanceTo(pos), lessThan(1e-9), reason: 'movement stops while paused');
    s.resume();
    expect(s.state, SessionState.playing);
  });

  test('falling respawns at the checkpoint and counts one death', () async {
    final (_, s) = await start('1-1');
    tickFor(s, 3.2);
    final w = s.world!;
    w.kill(DeathCause.fall);
    w.kill(DeathCause.fall); // second trigger in the same frame is ignored
    tickFor(s, 0.1);
    expect(s.state, SessionState.respawning);
    expect(s.deaths, 1);
    tickFor(s, 1.2);
    expect(s.state, SessionState.playing);
    expect(w.player.dead, isFalse);
  });

  test('completion is processed exactly once and restart clears the run', () async {
    final (app, s) = await start('1-1');
    tickFor(s, 3.2);
    final w = s.world!;
    final f = w.finish!;
    w.player.pos.set(f.pos.x, f.pos.y + 0.05, f.pos.z);
    tickFor(s, 0.5);
    expect(s.state, SessionState.completed);
    expect(s.rewards, isNotNull);
    expect(app.data.record('1-1').completions, 1);
    final coins = app.coins;
    tickFor(s, 2);
    expect(app.data.record('1-1').completions, 1);
    expect(app.coins, coins);
    s.restart();
    expect(s.state, SessionState.ready);
    expect(s.runTime, 0);
    expect(s.deaths, 0);
    expect(s.world!.coinsCollected, 0);
    expect(app.data.record('1-1').completed, isTrue, reason: 'restart never removes permanent progress');
  });
}
