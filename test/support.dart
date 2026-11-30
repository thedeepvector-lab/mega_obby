import 'dart:convert';
import 'dart:io';

import 'package:mega_obby/game/engine/level_data.dart';
import 'package:mega_obby/game/engine/world.dart';

/// Builds a minimal level from entity maps for physics tests.
LevelData testLevel(List<Map<String, dynamic>> entities, {List<num> spawn = const [0, 0, 0], bool doubleJump = false, double killY = -15}) {
  return LevelData.fromJson({
    'id': 't-1',
    'world': 1,
    'index': 1,
    'number': 1,
    'name': 'Test',
    'theme': 'sky',
    'difficulty': 1,
    'boss': false,
    'doubleJump': doubleJump,
    'expected': 60,
    'gold': 30,
    'silver': 45,
    'coins': 0,
    'checkpoints': 0,
    'killY': killY,
    'spawn': {'p': spawn, 'yaw': 0},
    'entities': entities,
  });
}

/// Platform whose top surface is at [top].
Map<String, dynamic> plat(double cx, double top, double cz, double sx, double sz, {String kind = 'solid', double thick = 1}) => {
      't': 'box',
      'k': kind,
      'p': [cx, top - thick / 2, cz],
      's': [sx, thick, sz],
      'c': '#FFFFFF',
    };

/// Steps the world for [seconds] with a constant input; [each] can tweak input per step.
void run(GameWorld w, double seconds, {double mx = 0, double mz = 0, void Function(GameWorld w, PlayerInput i)? each}) {
  final input = PlayerInput();
  final steps = (seconds * 120).round();
  for (var s = 0; s < steps; s++) {
    input.moveX = mx;
    input.moveZ = mz;
    input.jumpPressed = false;
    each?.call(w, input);
    w.step(input);
  }
}

Map<String, dynamic> readJson(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

List<LevelData> allLevels() {
  final index = readJson('assets/levels/index.json');
  return [
    for (final l in index['levels'] as List)
      LevelData.fromJson(readJson('assets/levels/level_${((l as Map)['number'] as int).toString().padLeft(2, '0')}.json')),
  ];
}
