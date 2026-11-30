import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../game/engine/avatar_model.dart';
import '../../services/audio_service.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/scene_view.dart';

Color rarityColor(Rarity r) => switch (r) {
      Rarity.common => const Color(0xFF8A96AD),
      Rarity.rare => T.sky,
      Rarity.epic => T.purple,
      Rarity.legendary => T.orange,
    };

(IconData, Color) itemVisual(CosmeticItem i) => switch (i.id) {
      'skin_classic' => (Icons.person_rounded, T.sky),
      'skin_explorer' => (Icons.hiking_rounded, const Color(0xFFC9A66B)),
      'skin_robot' => (Icons.smart_toy_rounded, const Color(0xFF8FA3BF)),
      'skin_ninja' => (Icons.sports_martial_arts_rounded, const Color(0xFF23242C)),
      'skin_astronaut' => (Icons.rocket_launch_rounded, const Color(0xFF5C6B85)),
      'skin_dino' => (Icons.pets_rounded, const Color(0xFF3BA552)),
      'skin_knight' => (Icons.shield_rounded, const Color(0xFF8892A0)),
      'hat_none' || 'face_smile' || 'trail_none' => (Icons.block_rounded, T.muted),
      'hat_party' => (Icons.celebration_rounded, T.pink),
      'hat_cap' => (Icons.sports_baseball_rounded, T.red),
      'hat_headphones' => (Icons.headphones_rounded, const Color(0xFFFF2BD6)),
      'hat_tophat' => (Icons.theater_comedy_rounded, T.navy),
      'hat_safari' => (Icons.wb_sunny_rounded, const Color(0xFFC9A66B)),
      'hat_halo' => (Icons.brightness_7_rounded, T.yellow),
      'hat_crown' => (Icons.workspace_premium_rounded, T.gold),
      'face_wink' => (Icons.sentiment_very_satisfied_rounded, T.orange),
      'face_determined' => (Icons.sentiment_neutral_rounded, T.red),
      'face_cool' => (Icons.dark_mode_rounded, T.navy),
      'trail_sparkle' => (Icons.auto_awesome_rounded, T.yellow),
      'trail_bubbles' => (Icons.bubble_chart_rounded, const Color(0xFF4FC3F7)),
      'trail_fire' => (Icons.local_fire_department_rounded, const Color(0xFFFF5A1F)),
      'trail_neon' => (Icons.bolt_rounded, const Color(0xFF00BCD4)),
      'trail_rainbow' => (Icons.looks_rounded, T.purple),
      'emote_cheer' => (Icons.sports_handball_rounded, T.green),
      'emote_wave' => (Icons.waving_hand_rounded, T.orange),
      'emote_dance' => (Icons.music_note_rounded, T.pink),
      'emote_spin' => (Icons.cyclone_rounded, T.sky),
      'emote_flip' => (Icons.sync_rounded, T.purple),
      _ => (Icons.star_rounded, T.sky),
    };

/// Look with one item applied (for try-on previews).
AvatarLook lookWith(AvatarLook base, CosmeticItem i) => switch (i.category) {
      CosmeticCategory.skin => base.copyWith(skin: i.id),
      CosmeticCategory.hat => base.copyWith(hat: i.id),
      CosmeticCategory.face => base.copyWith(face: i.id),
      CosmeticCategory.trail => base.copyWith(trail: i.id),
      CosmeticCategory.emote => base.copyWith(emote: i.id),
    };

class ItemTile extends StatelessWidget {
  final CosmeticItem item;
  final VoidCallback onTap;
  const ItemTile({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final owned = app.owns(item.id);
    final equipped = owned && app.isEquipped(item);
    final locked = app.isLocked(item);
    final (icon, color) = itemVisual(item);
    final rc = rarityColor(item.rarity);
    return Semantics(
      button: true,
      label: '${item.name}, ${rarityLabel(item.rarity)}, ${equipped ? 'equipped' : owned ? 'owned' : locked ? 'locked' : '${item.price} coins'}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: T.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: equipped ? T.green : rc.withOpacity(0.55), width: equipped ? 3.5 : 2),
            boxShadow: const [BoxShadow(color: Color(0x1F0B2A5B), offset: Offset(0, 4))],
          ),
          child: Column(children: [
            Container(
              height: 6,
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 0),
              decoration: BoxDecoration(color: rc, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6))),
            ),
            Expanded(
              child: Stack(alignment: Alignment.center, children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(color: color.withOpacity(0.14), shape: BoxShape.circle),
                  child: Icon(icon, size: 34, color: locked ? T.muted : color),
                ),
                if (locked)
                  Positioned(
                    right: 10,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: T.navy, shape: BoxShape.circle),
                      child: const Icon(Icons.lock_rounded, color: Colors.white, size: 14),
                    ),
                  ),
                if (equipped)
                  const Positioned(right: 10, top: 6, child: Icon(Icons.check_circle_rounded, color: T.green, size: 22)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.bodyStyle(T.ink, 13.5, FontWeight.w700)),
            ),
            const SizedBox(height: 4),
            Container(
              margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: equipped ? T.green : (owned ? T.skyLight : (locked ? T.cardAlt : T.navy)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (!owned && !locked) ...[const CoinIcon(size: 16), const SizedBox(width: 4)],
                Text(
                  equipped
                      ? 'EQUIPPED'
                      : owned
                          ? 'OWNED'
                          : locked
                              ? 'LV ${item.requiredLevel}'
                              : formatInt(item.price),
                  style: T.num(equipped ? Colors.white : (owned ? T.skyDeep : (locked ? T.muted : Colors.white)), 13),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Owned → equip. Otherwise show the try-on purchase dialog.
Future<void> onItemTap(BuildContext context, CosmeticItem item) async {
  final app = context.read<AppState>();
  if (app.owns(item.id)) {
    if (!app.isEquipped(item)) {
      app.equip(item);
      AudioService.instance.play(Sfx.click);
      showToast(context, '${item.name} equipped!', icon: Icons.checkroom_rounded);
    }
    return;
  }
  await showDialog<void>(context: context, builder: (_) => PurchaseDialog(item: item));
}

class PurchaseDialog extends StatefulWidget {
  final CosmeticItem item;
  const PurchaseDialog({super.key, required this.item});
  @override
  State<PurchaseDialog> createState() => _PurchaseDialogState();
}

class _PurchaseDialogState extends State<PurchaseDialog> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final item = widget.item;
    final locked = app.isLocked(item);
    final afford = app.coins >= item.price;
    final rc = rarityColor(item.rarity);
    final preview = lookWith(app.look, item);
    return Dialog(
      backgroundColor: T.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusLg)),
      insetPadding: const EdgeInsets.all(22),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Tag(rarityLabel(item.rarity), color: rc.withOpacity(0.15), textColor: rc),
            const SizedBox(width: 6),
            Tag(categoryLabel(item.category)),
            const Spacer(),
            IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
          ]),
          SizedBox(
            height: 230,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AvatarScene(
                look: preview,
                pose: item.category == CosmeticCategory.emote ? AvatarPose.emote : AvatarPose.idle,
                distance: item.category == CosmeticCategory.hat || item.category == CosmeticCategory.face ? 3.6 : 5.0,
                targetY: item.category == CosmeticCategory.hat || item.category == CosmeticCategory.face ? 1.5 : 1.05,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(item.name, style: T.h2()),
          if (item.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(item.description, textAlign: TextAlign.center, style: T.bodyStyle(T.ink2, 14)),
            ),
          const SizedBox(height: 6),
          Text('Cosmetic only: no gameplay advantage.', style: T.bodyStyle(T.muted, 12)),
          const SizedBox(height: 14),
          if (locked)
            Text('Reach player level ${item.requiredLevel} to unlock (you are level ${app.playerLevel}).',
                textAlign: TextAlign.center, style: T.bodyStyle(T.red, 14, FontWeight.w700))
          else if (!afford)
            Text('You need ${formatInt(item.price - app.coins)} more coins. Complete levels and missions to earn more!',
                textAlign: TextAlign.center, style: T.bodyStyle(T.orange, 14, FontWeight.w700)),
          const SizedBox(height: 10),
          ArcadeButton(
            label: 'BUY  ${formatInt(item.price)}',
            icon: Icons.shopping_cart_rounded,
            color: T.yellow,
            edge: T.yellowEdge,
            onTap: (locked || !afford || _busy)
                ? null
                : () {
                    setState(() => _busy = true);
                    final r = app.purchase(item);
                    final nav = Navigator.of(context);
                    if (r == PurchaseResult.ok) {
                      AudioService.instance.play(Sfx.purchase);
                      AudioService.instance.haptic(HapticStrength.medium);
                      app.equip(item);
                      nav.pop();
                      showToast(context, 'You got ${item.name}! Equipped.', icon: Icons.celebration_rounded, color: T.yellow);
                    } else {
                      setState(() => _busy = false);
                    }
                  },
          ),
        ]),
      ),
    );
  }
}
