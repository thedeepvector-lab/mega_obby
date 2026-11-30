import 'dart:ui';

enum FloorKind { clouds, lava, grid }

/// In-game look of a world: sky, fog, the plane far below and lighting.
class WorldTheme {
  final String id;
  final Color skyTop;
  final Color skyBottom;
  final Color fog;
  final Color floor;
  final Color floorAccent;
  final FloorKind floorKind;
  final double ambient;
  final bool neonEdges;
  final Color sun;
  final String music;

  const WorldTheme({
    required this.id,
    required this.skyTop,
    required this.skyBottom,
    required this.fog,
    required this.floor,
    required this.floorAccent,
    required this.floorKind,
    required this.ambient,
    required this.neonEdges,
    required this.sun,
    required this.music,
  });

  static const sky = WorldTheme(
    id: 'sky',
    skyTop: Color(0xFF3D9BFF),
    skyBottom: Color(0xFFBFE6FF),
    fog: Color(0xFFCDEBFF),
    floor: Color(0xFFF4FAFF),
    floorAccent: Color(0xFFDDEFFF),
    floorKind: FloorKind.clouds,
    ambient: 0.58,
    neonEdges: false,
    sun: Color(0xFFFFF4C2),
    music: 'music_sky',
  );

  static const lava = WorldTheme(
    id: 'lava',
    skyTop: Color(0xFF2A0E14),
    skyBottom: Color(0xFFE2542A),
    fog: Color(0xFF8A2E1E),
    floor: Color(0xFFFF5A1F),
    floorAccent: Color(0xFFFFC23D),
    floorKind: FloorKind.lava,
    ambient: 0.5,
    neonEdges: false,
    sun: Color(0xFFFFB347),
    music: 'music_lava',
  );

  static const neon = WorldTheme(
    id: 'neon',
    skyTop: Color(0xFF07061C),
    skyBottom: Color(0xFF3A1366),
    fog: Color(0xFF1A0F3D),
    floor: Color(0xFF0B0A24),
    floorAccent: Color(0xFFFF2BD6),
    floorKind: FloorKind.grid,
    ambient: 0.55,
    neonEdges: true,
    sun: Color(0xFFFF6BE8),
    music: 'music_neon',
  );

  static WorldTheme byId(String id) => switch (id) {
        'lava' => lava,
        'neon' => neon,
        _ => sky,
      };
}
