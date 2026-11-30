import '../math/vec.dart';

typedef Json = Map<String, dynamic>;

double _d(dynamic v, [double fallback = 0]) => v is num ? v.toDouble() : fallback;

/// Level metadata from assets/levels/index.json (everything except geometry).
class LevelMeta {
  final String id;
  final int world;
  final int index;
  final int number;
  final String name;
  final String theme;
  final int difficulty;
  final bool boss;
  final bool doubleJump;
  final int expected;
  final int gold;
  final int silver;
  final int coins;
  final int checkpoints;

  const LevelMeta({
    required this.id,
    required this.world,
    required this.index,
    required this.number,
    required this.name,
    required this.theme,
    required this.difficulty,
    required this.boss,
    required this.doubleJump,
    required this.expected,
    required this.gold,
    required this.silver,
    required this.coins,
    required this.checkpoints,
  });

  factory LevelMeta.fromJson(Json j) => LevelMeta(
        id: j['id'] as String,
        world: (j['world'] as num).toInt(),
        index: (j['index'] as num).toInt(),
        number: (j['number'] as num).toInt(),
        name: j['name'] as String,
        theme: j['theme'] as String,
        difficulty: (j['difficulty'] as num).toInt(),
        boss: j['boss'] == true,
        doubleJump: j['doubleJump'] == true,
        expected: (j['expected'] as num).toInt(),
        gold: (j['gold'] as num).toInt(),
        silver: (j['silver'] as num).toInt(),
        coins: (j['coins'] as num).toInt(),
        checkpoints: (j['checkpoints'] as num).toInt(),
      );

  String get assetPath => 'assets/levels/level_${number.toString().padLeft(2, '0')}.json';

  String get difficultyLabel => const ['Easy', 'Easy', 'Medium', 'Hard', 'Very hard', 'Extreme'][difficulty < 0 ? 0 : (difficulty > 5 ? 5 : difficulty)];
}

class RisingLava {
  final double start, speed, delay;
  const RisingLava(this.start, this.speed, this.delay);
}

/// Full level: metadata plus the entity list used to build a [GameWorld].
class LevelData {
  final LevelMeta meta;
  final Vec3 spawn;
  final double spawnYaw;
  final double killY;
  final RisingLava? risingLava;
  final List<Json> entities;

  LevelData({
    required this.meta,
    required this.spawn,
    required this.spawnYaw,
    required this.killY,
    required this.risingLava,
    required this.entities,
  });

  factory LevelData.fromJson(Json j) {
    final sp = j['spawn'] as Json;
    final rl = j['risingLava'] as Json?;
    return LevelData(
      meta: LevelMeta.fromJson(j),
      spawn: Vec3.fromList(sp['p'] as List),
      spawnYaw: _d(sp['yaw']),
      killY: _d(j['killY'], -20),
      risingLava: rl == null ? null : RisingLava(_d(rl['start']), _d(rl['speed']), _d(rl['delay'])),
      entities: (j['entities'] as List).cast<Json>(),
    );
  }
}
