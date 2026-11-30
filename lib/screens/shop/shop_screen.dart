import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import 'cosmetic_widgets.dart';

enum _Sort { featured, priceLow, priceHigh }

/// Cosmetic catalogue with category / rarity / ownership filters.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  CosmeticCategory? _cat;
  Rarity? _rarity;
  bool _hideOwned = false;
  _Sort _sort = _Sort.featured;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    var items = Catalog.items.where((i) => !i.starter).where((i) {
      if (_cat != null && i.category != _cat) return false;
      if (_rarity != null && i.rarity != _rarity) return false;
      if (_hideOwned && app.owns(i.id)) return false;
      return true;
    }).toList();
    switch (_sort) {
      case _Sort.priceLow:
        items.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.priceHigh:
        items.sort((a, b) => b.price.compareTo(a.price));
      case _Sort.featured:
        // Affordable, unowned items first so there is always something to aim for.
        items.sort((a, b) {
          int score(CosmeticItem i) => app.owns(i.id) ? 2 : (app.isLocked(i) ? 1 : 0);
          final s = score(a).compareTo(score(b));
          return s != 0 ? s : a.price.compareTo(b.price);
        });
    }
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Row(children: [
            Text('SHOP', style: T.h1().copyWith(shadows: T.textOutline)),
            const Spacer(),
            CoinPill(coins: app.coins),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('Every item is cosmetic. Coins come from levels, gems, missions and daily rewards.',
              style: T.bodyStyle(Colors.white, 13, FontWeight.w600)),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            _Chip(label: 'All', selected: _cat == null, onTap: () => setState(() => _cat = null)),
            for (final c in CosmeticCategory.values)
              _Chip(label: categoryLabel(c), selected: _cat == c, onTap: () => setState(() => _cat = c)),
          ]),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            _Chip(label: 'Any rarity', selected: _rarity == null, onTap: () => setState(() => _rarity = null), small: true),
            for (final r in Rarity.values)
              _Chip(label: rarityLabel(r), selected: _rarity == r, color: rarityColor(r), onTap: () => setState(() => _rarity = r), small: true),
            _Chip(label: _hideOwned ? 'Hiding owned' : 'Show owned', selected: _hideOwned, onTap: () => setState(() => _hideOwned = !_hideOwned), small: true),
            _Chip(
              label: switch (_sort) { _Sort.featured => 'Sort: featured', _Sort.priceLow => 'Sort: price ↑', _Sort.priceHigh => 'Sort: price ↓' },
              selected: false,
              onTap: () => setState(() => _sort = _Sort.values[(_sort.index + 1) % _Sort.values.length]),
              small: true,
            ),
          ]),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: const BoxDecoration(color: T.cardAlt, borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusLg))),
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(30),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.inventory_2_rounded, size: 52, color: T.muted),
                        const SizedBox(height: 8),
                        Text('Nothing here!', style: T.h3()),
                        Text('You own everything that matches these filters.', textAlign: TextAlign.center, style: T.bodyStyle(T.ink2, 14)),
                      ]),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 130, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.78),
                    itemCount: items.length,
                    itemBuilder: (_, i) => ItemTile(item: items[i], onTap: () => onItemTap(context, items[i])),
                  ),
          ),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final bool small;
  const _Chip({required this.label, required this.selected, required this.onTap, this.color = T.navy, this.small = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(horizontal: small ? 12 : 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color : Colors.white.withOpacity(0.92),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2),
          ),
          child: Text(label, style: T.num(selected ? Colors.white : T.ink, small ? 13.5 : 15.5)),
        ),
      ),
    );
  }
}
