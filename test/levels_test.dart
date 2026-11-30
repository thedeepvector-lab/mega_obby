import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mega_obby/game/engine/avatar_model.dart';
import 'package:mega_obby/game/engine/world.dart';
import 'package:mega_obby/game/engine/world_theme.dart';
import 'package:mega_obby/game/math/vec.dart';
import 'package:mega_obby/game/render/camera.dart';
import 'package:mega_obby/game/render/particles.dart';
import 'package:mega_obby/game/render/scene_renderer.dart';

import 'support.dart';

void main() {
  final levels = allLevels();

  test('30 levels across 3 worlds, numbered 1..30', () {
    expect(levels.length, 30);
    for (var i = 0; i < 30; i++) {
      expect(levels[i].meta.number, i + 1);
      expect(levels[i].meta.world, i ~/ 10 + 1);
    }
    expect(levels.where((l) => l.meta.boss).length, 3);
  });

  for (final lvl in levels) {
    final m = lvl.meta;
    test('level ${m.id} ${m.name}: structure, spawn and timers', () {
      final w = GameWorld(lvl);
      expect(w.finish, isNotNull, reason: 'finish');
      expect(w.gems.length, 1, reason: 'one hidden gem');
      expect(w.coins.length, greaterThanOrEqualTo(12));
      expect(w.coins.length, m.coins);
      expect(w.checkpoints, isNotEmpty);
      expect(m.gold, lessThan(m.silver));
      expect(m.silver, lessThanOrEqualTo(m.expected));
      // Player settles on the start platform and survives idling.
      run(w, 2);
      expect(w.player.dead, isFalse);
      expect(w.player.grounded, isTrue);
      // Every checkpoint is a valid respawn point.
      for (final cp in w.checkpoints) {
        w.activeCheckpoint = cp;
        w.respawn();
        run(w, 0.6);
        expect(w.player.dead, isFalse, reason: 'checkpoint ${cp.index} respawn');
        expect(w.player.pos.y, closeTo(cp.pos.y, 0.35), reason: 'checkpoint ${cp.index} height');
      }
    });
  }

  test('renderer draws every level from spawn and checkpoints without errors', () {
    final cam = Camera3D();
    for (final lvl in levels) {
      final w = GameWorld(lvl);
      final r = SceneRenderer(cam, WorldTheme.byId(lvl.meta.theme));
      final ps = ParticleSystem()..burst(0, 1, 0, 0xFFFFFFFF);
      final points = [w.level.spawn, for (final c in w.checkpoints) c.pos];
      for (final p in points) {
        for (final yaw in [lvl.spawnYaw, lvl.spawnYaw + 1.6, lvl.spawnYaw + 3.1]) {
          cam
            ..yaw = yaw
            ..pitch = 0.42
            ..distance = 7.5;
          cam.target.set(p.x, p.y + 1.3, p.z);
          final rec = PictureRecorder();
          final canvas = Canvas(rec);
          final parts = buildAvatar(look: const AvatarLook(), feet: w.player.pos, facing: 0, pose: AvatarPose.run, time: 1, speed: 6);
          r.render(canvas, const Size(900, 420), world: w, avatar: parts, particles: ps, time: 1.5);
          rec.endRecording().dispose();
        }
      }
      expect(r.batch.triangles, greaterThan(0));
    }
  });

  test('every skin, hat, face and emote builds a valid avatar', () {
    const skins = ['skin_classic', 'skin_robot', 'skin_astronaut', 'skin_ninja', 'skin_dino', 'skin_explorer', 'skin_knight'];
    const hats = ['hat_none', 'hat_cap', 'hat_crown', 'hat_headphones', 'hat_tophat', 'hat_party', 'hat_halo', 'hat_safari'];
    const faces = ['face_smile', 'face_cool', 'face_wink', 'face_determined'];
    for (final s in skins) {
      for (final h in hats) {
        for (final f in faces) {
          final parts = buildAvatar(
            look: AvatarLook(skin: s, hat: h, face: f),
            feet: Vec3(0, 0, 0),
            facing: 0.3,
            pose: AvatarPose.emote,
            time: 0.7,
          );
          expect(parts.length, greaterThan(10));
          for (final p in parts) {
            expect(p.c.y.isFinite && p.hx > 0 && p.hy > 0 && p.hz > 0, isTrue);
          }
        }
      }
    }
  });
}
