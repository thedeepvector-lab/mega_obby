import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../game/engine/avatar_model.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/scene_view.dart';
import '../shop/cosmetic_widgets.dart';

/// Avatar customisation: live preview + equip owned items + shirt colour.
class AvatarScreen extends StatefulWidget {
  const AvatarScreen({super.key});
  @override
  State<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends State<AvatarScreen> {
  // 0..4 = catalogue categories, 5 = colours
  int _tab = 0;

  static const _tabs = [
    (Icons.person_rounded, 'Skins'),
    (Icons.face_retouching_natural_rounded, 'Hats'),
    (Icons.emoji_emotions_rounded, 'Faces'),
    (Icons.auto_awesome_rounded, 'Trails'),
    (Icons.celebration_rounded, 'Emotes'),
    (Icons.palette_rounded, 'Colours'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final look = app.look;
    final cat = _tab < 5 ? CosmeticCategory.values[_tab] : null;
    final owned = Catalog.items.where((i) => app.owns(i.id)).length;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(children: [
            Text('AVATAR', style: T.h1().copyWith(shadows: T.textOutline)),
            const SizedBox(width: 10),
            Tag('$owned/${Catalog.items.length} owned', color: T.navy, textColor: Colors.white),
            const Spacer(),
            CoinPill(coins: app.coins),
          ]),
        ),
        SizedBox(
          height: 250,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(T.radiusLg),
              child: AvatarScene(
                look: look,
                pose: _tab == 4 ? AvatarPose.emote : AvatarPose.idle,
                distance: 5.0,
                pitch: 0.18,
                targetY: 1.1,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _tabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final sel = i == _tab;
              return GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: sel ? T.navy : Colors.white.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(children: [
                    Icon(_tabs[i].$1, size: 20, color: sel ? T.yellow : T.ink2),
                    const SizedBox(width: 6),
                    Text(_tabs[i].$2, style: T.num(sel ? Colors.white : T.ink, 15)),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: const BoxDecoration(
              color: T.cardAlt,
              borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusLg)),
            ),
            child: cat == null ? _ColorPicker(app: app) : _ItemGrid(category: cat),
          ),
        ),
      ]),
    );
  }
}

class _ItemGrid extends StatelessWidget {
  final CosmeticCategory category;
  const _ItemGrid({required this.category});

  @override
  Widget build(BuildContext context) {
    final items = Catalog.ofCategory(category);
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 130, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.78),
      itemCount: items.length,
      itemBuilder: (_, i) => ItemTile(item: items[i], onTap: () => onItemTap(context, items[i])),
    );
  }
}

class _ColorPicker extends StatelessWidget {
  final AppState app;
  const _ColorPicker({required this.app});

  @override
  Widget build(BuildContext context) {
    final classic = app.look.skin == 'skin_classic';
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('SHIRT COLOUR', style: T.label()),
      const SizedBox(height: 4),
      Text(classic ? 'Free for the Classic skin. Pick your favourite!' : 'Shirt colours apply to the Classic skin. Equip it to see your colour.',
          style: T.bodyStyle(T.ink2, 13.5)),
      const SizedBox(height: 12),
      Wrap(spacing: 12, runSpacing: 12, children: [
        for (final c in Catalog.bodyColors)
          GestureDetector(
            onTap: () => app.setBodyColor(c),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Color(c),
                shape: BoxShape.circle,
                border: Border.all(color: app.look.bodyColor == c ? T.navy : Colors.white, width: app.look.bodyColor == c ? 4 : 3),
                boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 3))],
              ),
              child: app.look.bodyColor == c ? Icon(Icons.check_rounded, color: c == 0xFFFFFFFF ? T.ink : Colors.white) : null,
            ),
          ),
      ]),
      if (!classic) ...[
        const SizedBox(height: 16),
        ArcadeButton.small(
          label: 'EQUIP CLASSIC',
          icon: Icons.person_rounded,
          onTap: () => app.equip(Catalog.byId['skin_classic']!),
        ),
      ],
    ]);
  }
}
