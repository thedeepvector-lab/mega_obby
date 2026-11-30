import 'package:flutter_test/flutter_test.dart';
import 'package:mega_obby/game/engine/physics_config.dart';
import 'package:mega_obby/game/engine/world.dart';

import 'support.dart';

void main() {
  test('Dart physics constants match the level validator (index.json)', () {
    final p = readJson('assets/levels/index.json')['physics'] as Map<String, dynamic>;
    expect(p['gravity'], PhysicsConfig.gravity);
    expect(p['jumpVelocity'], PhysicsConfig.jumpVelocity);
    expect(p['doubleJumpVelocity'], PhysicsConfig.doubleJumpVelocity);
    expect(p['runSpeed'], PhysicsConfig.runSpeed);
    expect(p['boostMultiplier'], PhysicsConfig.boostMultiplier);
    expect(p['bounceVelocity'], PhysicsConfig.bounceVelocity);
    expect(p['lowGravityMultiplier'], PhysicsConfig.lowGravityMultiplier);
    expect(p['halfWidth'], PhysicsConfig.halfWidth);
  });

  GameWorld gapWorld(double gap) => GameWorld(testLevel([
        plat(0, 0, 4, 4, 12), // z -2..10
        plat(0, 0, 10 + gap + 3, 4, 6),
      ]));

  void jumpAtEdge(GameWorld w, PlayerInput i) {
    if (w.player.grounded && w.player.pos.z > 9.75 && w.player.pos.z < 10.3) i.jumpPressed = true;
  }

  test('player stands still on a platform', () {
    final w = GameWorld(testLevel([plat(0, 0, 0, 6, 6)]));
    run(w, 1);
    expect(w.player.grounded, isTrue);
    expect(w.player.pos.y, closeTo(0, 0.01));
    expect(w.player.dead, isFalse);
  });

  test('a running jump clears a 3.6 m gap (World 1 maximum)', () {
    final w = gapWorld(3.6);
    run(w, 2.6, mz: 1, each: jumpAtEdge);
    expect(w.player.dead, isFalse);
    expect(w.player.grounded, isTrue);
    expect(w.player.pos.z, greaterThan(13.6));
  });

  test('a 7.5 m gap is impossible without help', () {
    final w = gapWorld(7.5);
    run(w, 4, mz: 1, each: jumpAtEdge);
    expect(w.player.dead, isTrue);
  });

  test('coyote time allows a jump just after leaving the ledge', () {
    final w = GameWorld(testLevel([plat(0, 0, 4, 4, 12), plat(0, 0, 16, 4, 6)]));
    var left = false;
    var jumped = false;
    run(w, 2.5, mz: 1, each: (w, i) {
      if (!left && !w.player.grounded && w.player.pos.z > 10) {
        left = true;
        i.jumpPressed = true;
      }
      if (w.events.any((e) => e.type == WorldEventType.jump)) jumped = true;
      w.events.clear();
    });
    expect(left, isTrue);
    expect(jumped, isTrue);
  });

  test('jump buffering fires on landing', () {
    final w = GameWorld(testLevel([plat(0, 0, 0, 8, 8)], spawn: [0, 3, 0]));
    var pressed = false;
    var jumps = 0;
    run(w, 1.5, each: (w, i) {
      if (!pressed && w.player.vel.y < 0 && w.player.pos.y < 0.6) {
        pressed = true;
        i.jumpPressed = true;
      }
      jumps += w.events.where((e) => e.type == WorldEventType.jump).length;
      w.events.clear();
    });
    expect(pressed, isTrue);
    expect(jumps, 1);
  });

  test('double jump only works in levels that enable it', () {
    for (final enabled in [false, true]) {
      final w = GameWorld(testLevel([plat(0, 0, 0, 8, 8)], doubleJump: enabled));
      run(w, 0.3);
      var phase = 0;
      var maxY = 0.0;
      run(w, 1.4, each: (w, i) {
        if (phase == 0) {
          i.jumpPressed = true;
          phase = 1;
        } else if (phase == 1 && w.player.vel.y < 2) {
          i.jumpPressed = true;
          phase = 2;
        }
        if (w.player.pos.y > maxY) maxY = w.player.pos.y;
      });
      if (enabled) {
        expect(maxY, greaterThan(3.0));
      } else {
        expect(maxY, lessThan(2.2));
      }
    }
  });

  test('moving platforms carry the player', () {
    final w = GameWorld(testLevel([
      {
        't': 'mover',
        'p': [0, -0.3, 0],
        'p2': [6, -0.3, 0],
        's': [3, 0.6, 3],
        'c': '#FFFFFF',
        'T': 4,
        'ph': 0
      },
    ]));
    run(w, 2.0);
    expect(w.player.dead, isFalse);
    expect(w.player.pos.x, greaterThan(5.0));
  });

  test('crumbling platforms drop the player, respawn restores them', () {
    final w = GameWorld(testLevel([plat(0, 0, 0, 3, 3, kind: 'collapse')]));
    run(w, 4);
    expect(w.player.dead, isTrue);
    w.respawn();
    expect(w.solids.first.active, isTrue);
    run(w, 0.2);
    expect(w.player.grounded, isTrue);
  });

  test('bounce pads launch the player high', () {
    final w = GameWorld(testLevel([plat(0, 0, 0, 8, 8), plat(0, 0.2, 2, 1.6, 1.6, kind: 'bounce', thick: 0.2)]));
    var maxY = 0.0;
    run(w, 1.5, mz: 1, each: (w, _) {
      if (w.player.pos.y > maxY) maxY = w.player.pos.y;
    });
    expect(maxY, greaterThan(4));
  });

  test('lava kills, checkpoints set the respawn point', () {
    final w = GameWorld(testLevel([
      plat(0, 0, 10, 6, 26),
      {
        't': 'cp',
        'p': [0, 0, 6],
        'yaw': 0,
        'i': 1
      },
      {
        't': 'box',
        'k': 'lava',
        'p': [0, -0.35, 14],
        's': [6, 0.72, 2],
        'c': '#FF5A1F'
      },
    ]));
    run(w, 3, mz: 1);
    expect(w.activeCheckpoint?.index, 1);
    expect(w.player.dead, isTrue);
    expect(w.events.any((e) => e.type == WorldEventType.death && e.cause == DeathCause.lava), isTrue);
    w.respawn();
    expect(w.player.pos.z, closeTo(6, 0.01));
    expect(w.player.dead, isFalse);
  });

  test('finish triggers exactly once', () {
    final w = GameWorld(testLevel([
      plat(0, 0, 6, 8, 16),
      {
        't': 'finish',
        'p': [0, 0, 6],
        'yaw': 0,
        'w': 7
      },
    ]));
    var finishes = 0;
    run(w, 3, mz: 1, each: (w, _) {
      finishes += w.events.where((e) => e.type == WorldEventType.finish).length;
      w.events.clear();
    });
    expect(finishes, 1);
    expect(w.player.finished, isTrue);
  });

  test('coins are collected once', () {
    final w = GameWorld(testLevel([
      plat(0, 0, 6, 6, 16),
      {
        't': 'coin',
        'p': [0, 1, 4]
      },
    ]));
    run(w, 2, mz: 1);
    expect(w.coinsCollected, 1);
    expect(w.events.where((e) => e.type == WorldEventType.coin).length, 1);
  });
}
