/// Cosmetic catalogue. Everything here is purely visual: no item changes jump
/// height, speed or any other gameplay value (PRD §5 fairness rule).
enum CosmeticCategory { skin, hat, face, trail, emote }

enum Rarity { common, rare, epic, legendary }

class CosmeticItem {
  final String id;
  final String name;
  final CosmeticCategory category;
  final Rarity rarity;
  final int price;

  /// Player level required before it can be bought (0 = none).
  final int requiredLevel;

  /// Owned from the start.
  final bool starter;
  final String description;

  /// Trail / effect colours (ARGB) for trails, used by the particle system.
  final List<int> colors;

  const CosmeticItem({
    required this.id,
    required this.name,
    required this.category,
    required this.rarity,
    this.price = 0,
    this.requiredLevel = 0,
    this.starter = false,
    this.description = '',
    this.colors = const [],
  });
}

class Catalog {
  static const List<CosmeticItem> items = [
    // Skins
    CosmeticItem(id: 'skin_classic', name: 'Classic', category: CosmeticCategory.skin, rarity: Rarity.common, starter: true, description: 'The original block hero. Pick any shirt colour.'),
    CosmeticItem(id: 'skin_explorer', name: 'Explorer', category: CosmeticCategory.skin, rarity: Rarity.rare, price: 450, description: 'Safari hat, backpack and a taste for adventure.'),
    CosmeticItem(id: 'skin_robot', name: 'Robot', category: CosmeticCategory.skin, rarity: Rarity.rare, price: 550, description: 'Polished steel with a blinking antenna.'),
    CosmeticItem(id: 'skin_ninja', name: 'Ninja', category: CosmeticCategory.skin, rarity: Rarity.rare, price: 600, description: 'Silent, swift and very stylish.'),
    CosmeticItem(id: 'skin_astronaut', name: 'Astronaut', category: CosmeticCategory.skin, rarity: Rarity.epic, price: 950, requiredLevel: 4, description: 'Space suit, big helmet, zero fear of heights.'),
    CosmeticItem(id: 'skin_dino', name: 'Dino', category: CosmeticCategory.skin, rarity: Rarity.epic, price: 1050, requiredLevel: 5, description: 'Rawr! Comes with spikes and a tail.'),
    CosmeticItem(id: 'skin_knight', name: 'Knight', category: CosmeticCategory.skin, rarity: Rarity.legendary, price: 1600, requiredLevel: 8, description: 'Shining armour with a royal plume.'),
    // Hats
    CosmeticItem(id: 'hat_none', name: 'No hat', category: CosmeticCategory.hat, rarity: Rarity.common, starter: true),
    CosmeticItem(id: 'hat_party', name: 'Party Hat', category: CosmeticCategory.hat, rarity: Rarity.common, price: 120, description: 'Every finish line is a party.'),
    CosmeticItem(id: 'hat_cap', name: 'Red Cap', category: CosmeticCategory.hat, rarity: Rarity.common, price: 150),
    CosmeticItem(id: 'hat_headphones', name: 'Headphones', category: CosmeticCategory.hat, rarity: Rarity.rare, price: 300, description: 'Feel the beat of every jump.'),
    CosmeticItem(id: 'hat_tophat', name: 'Top Hat', category: CosmeticCategory.hat, rarity: Rarity.rare, price: 350),
    CosmeticItem(id: 'hat_safari', name: 'Safari Hat', category: CosmeticCategory.hat, rarity: Rarity.common, price: 180),
    CosmeticItem(id: 'hat_halo', name: 'Halo', category: CosmeticCategory.hat, rarity: Rarity.epic, price: 800, requiredLevel: 6, description: 'For angelic runs.'),
    CosmeticItem(id: 'hat_crown', name: 'Crown', category: CosmeticCategory.hat, rarity: Rarity.legendary, price: 1400, requiredLevel: 10, description: 'Ruler of the obby.'),
    // Faces
    CosmeticItem(id: 'face_smile', name: 'Smile', category: CosmeticCategory.face, rarity: Rarity.common, starter: true),
    CosmeticItem(id: 'face_wink', name: 'Wink', category: CosmeticCategory.face, rarity: Rarity.common, price: 100),
    CosmeticItem(id: 'face_determined', name: 'Determined', category: CosmeticCategory.face, rarity: Rarity.common, price: 120),
    CosmeticItem(id: 'face_cool', name: 'Cool Shades', category: CosmeticCategory.face, rarity: Rarity.rare, price: 300),
    // Trails & effects
    CosmeticItem(id: 'trail_none', name: 'No trail', category: CosmeticCategory.trail, rarity: Rarity.common, starter: true),
    CosmeticItem(id: 'trail_sparkle', name: 'Sparkle', category: CosmeticCategory.trail, rarity: Rarity.common, price: 200, colors: [0xFFFFE27A, 0xFFFFFFFF], description: 'Golden sparkles on every step and jump.'),
    CosmeticItem(id: 'trail_bubbles', name: 'Bubbles', category: CosmeticCategory.trail, rarity: Rarity.common, price: 250, requiredLevel: 2, colors: [0xCC8FD3FF, 0xCCFFFFFF]),
    CosmeticItem(id: 'trail_fire', name: 'Fire', category: CosmeticCategory.trail, rarity: Rarity.rare, price: 450, colors: [0xFFFF5A1F, 0xFFFFB020, 0xFFFFE27A]),
    CosmeticItem(id: 'trail_neon', name: 'Neon', category: CosmeticCategory.trail, rarity: Rarity.rare, price: 500, colors: [0xFF22F0FF, 0xFFFF2BD6]),
    CosmeticItem(id: 'trail_rainbow', name: 'Rainbow', category: CosmeticCategory.trail, rarity: Rarity.epic, price: 900, requiredLevel: 5, colors: [0xFFFF4757, 0xFFFF9F43, 0xFFFFD23F, 0xFF58D26B, 0xFF4FA3FF, 0xFFB07CFF]),
    // Victory emotes
    CosmeticItem(id: 'emote_cheer', name: 'Cheer', category: CosmeticCategory.emote, rarity: Rarity.common, starter: true),
    CosmeticItem(id: 'emote_wave', name: 'Wave', category: CosmeticCategory.emote, rarity: Rarity.common, price: 150),
    CosmeticItem(id: 'emote_dance', name: 'Dance', category: CosmeticCategory.emote, rarity: Rarity.common, price: 220),
    CosmeticItem(id: 'emote_spin', name: 'Spin', category: CosmeticCategory.emote, rarity: Rarity.rare, price: 350, requiredLevel: 3),
    CosmeticItem(id: 'emote_flip', name: 'Backflip', category: CosmeticCategory.emote, rarity: Rarity.epic, price: 700, requiredLevel: 6),
  ];

  static final Map<String, CosmeticItem> byId = {for (final i in items) i.id: i};

  static List<CosmeticItem> ofCategory(CosmeticCategory c) => items.where((i) => i.category == c).toList();

  static Set<String> get starterIds => {for (final i in items) if (i.starter) i.id};

  /// Shirt colours for the Classic skin (free customisation).
  static const List<int> bodyColors = [
    0xFF2E8BFF,
    0xFFFF4757,
    0xFF2ECC71,
    0xFFFFB020,
    0xFFB07CFF,
    0xFFFF7AB6,
    0xFF1B1E24,
    0xFFFFFFFF,
    0xFF00C2B8,
    0xFFFF6B1F,
    0xFF6C5CE7,
    0xFF8BC34A,
  ];
}

String categoryLabel(CosmeticCategory c) => switch (c) {
      CosmeticCategory.skin => 'Skins',
      CosmeticCategory.hat => 'Hats',
      CosmeticCategory.face => 'Faces',
      CosmeticCategory.trail => 'Trails',
      CosmeticCategory.emote => 'Emotes',
    };

String rarityLabel(Rarity r) => switch (r) {
      Rarity.common => 'Common',
      Rarity.rare => 'Rare',
      Rarity.epic => 'Epic',
      Rarity.legendary => 'Legendary',
    };
