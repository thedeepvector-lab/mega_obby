import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../theme/tokens.dart';

/// Chunky arcade button with a darker bottom edge that squashes on press.
class ArcadeButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final Color edge;
  final Color textColor;
  final VoidCallback? onTap;
  final double height;
  final double fontSize;
  final bool expand;
  final int badge;
  final String? semanticLabel;

  const ArcadeButton({
    super.key,
    required this.label,
    this.icon,
    this.color = T.green,
    this.edge = T.greenEdge,
    this.textColor = Colors.white,
    this.onTap,
    this.height = 58,
    this.fontSize = 22,
    this.expand = true,
    this.badge = 0,
    this.semanticLabel,
  });

  const ArcadeButton.small({
    super.key,
    required this.label,
    this.icon,
    this.color = T.blue,
    this.edge = T.blueEdge,
    this.textColor = Colors.white,
    this.onTap,
    this.height = 44,
    this.fontSize = 17,
    this.expand = false,
    this.badge = 0,
    this.semanticLabel,
  });

  @override
  State<ArcadeButton> createState() => _ArcadeButtonState();
}

class _ArcadeButtonState extends State<ArcadeButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final face = enabled ? widget.color : T.grey;
    final edge = enabled ? widget.edge : T.greyEdge;
    const depth = 5.0;
    final h = widget.height;
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, color: widget.textColor, size: widget.fontSize + 6, shadows: T.textOutline),
          if (widget.label.isNotEmpty) const SizedBox(width: 10),
        ],
        if (widget.label.isNotEmpty)
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.num(widget.textColor, widget.fontSize).copyWith(shadows: widget.textColor == Colors.white ? T.textOutline : null),
            ),
          ),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled
            ? () {
                AudioService.instance.play(Sfx.click, volume: 0.7);
                AudioService.instance.haptic(HapticStrength.select);
                widget.onTap!();
              }
            : null,
        child: SizedBox(
          height: h + depth,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: depth,
                height: h,
                child: DecoratedBox(decoration: BoxDecoration(color: edge, borderRadius: BorderRadius.circular(h * 0.32))),
              ),
              AnimatedPadding(
                duration: const Duration(milliseconds: 60),
                padding: EdgeInsets.only(top: _down ? depth - 1 : 0, bottom: _down ? 1 : depth),
                child: Container(
                  height: h,
                  padding: EdgeInsets.symmetric(horizontal: h * 0.36),
                  decoration: BoxDecoration(
                    color: face,
                    borderRadius: BorderRadius.circular(h * 0.32),
                    border: Border.all(color: Colors.white.withOpacity(0.25), width: 2),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Glossy highlight band.
                      Positioned(
                        left: 6,
                        right: 6,
                        top: 4,
                        height: h * 0.28,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(h),
                          ),
                        ),
                      ),
                      content,
                    ],
                  ),
                ),
              ),
              if (widget.badge > 0)
                Positioned(
                  right: -4,
                  top: -8,
                  child: CountBadge(count: widget.badge),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class CountBadge extends StatelessWidget {
  final int count;
  const CountBadge({super.key, required this.count});
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 24),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: T.red, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white, width: 2.5)),
        child: Text('$count', textAlign: TextAlign.center, style: T.num(Colors.white, 13)),
      );
}

/// Dark rounded pill showing a currency value (coins, XP…).
class StatPill extends StatelessWidget {
  final Widget leading;
  final String value;
  final VoidCallback? onTap;
  final Color color;
  const StatPill({super.key, required this.leading, required this.value, this.onTap, this.color = T.navy});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.only(left: 4, right: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.86),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withOpacity(0.18), width: 1.5),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          leading,
          const SizedBox(width: 8),
          Text(value, style: T.num(Colors.white, 18)),
        ]),
      ),
    );
  }
}

class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 32});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: T.coin,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFD9A400), width: size * 0.09),
        ),
        alignment: Alignment.center,
        child: Icon(Icons.star_rounded, size: size * 0.6, color: const Color(0xFFD99A00)),
      );
}

class GemIcon extends StatelessWidget {
  final double size;
  final bool found;
  const GemIcon({super.key, this.size = 22, this.found = true});
  @override
  Widget build(BuildContext context) => Icon(Icons.diamond_rounded, size: size, color: found ? T.gem : T.grey);
}

class CoinPill extends StatelessWidget {
  final int coins;
  final VoidCallback? onTap;
  const CoinPill({super.key, required this.coins, this.onTap});
  @override
  Widget build(BuildContext context) => StatPill(leading: const CoinIcon(), value: formatInt(coins), onTap: onTap);
}

/// White rounded card.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;
  final VoidCallback? onTap;
  final Color? borderColor;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = T.card, this.radius = T.radius, this.onTap, this.borderColor});

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? Colors.black.withOpacity(0.04), width: borderColor == null ? 1 : 2.5),
        boxShadow: const [BoxShadow(color: Color(0x1F0B2A5B), offset: Offset(0, 5), blurRadius: 0)],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: box);
  }
}

class StarRow extends StatelessWidget {
  final int stars;
  final double size;
  final int max;
  const StarRow({super.key, required this.stars, this.size = 20, this.max = 3});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < max; i++)
            Icon(
              Icons.star_rounded,
              size: size,
              color: i < stars ? T.gold : Colors.black.withOpacity(0.15),
              shadows: i < stars ? const [Shadow(color: Color(0xFFD99A00), offset: Offset(0, 1.5))] : null,
            ),
        ],
      );
}

class MedalBadge extends StatelessWidget {
  final int stars;
  final double size;
  const MedalBadge({super.key, required this.stars, this.size = 34});
  @override
  Widget build(BuildContext context) {
    final c = medalColor(stars);
    final label = switch (stars) { 3 => 'G', 2 => 'S', 1 => 'B', _ => '–' };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size * 0.08),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.18), offset: const Offset(0, 2))],
      ),
      alignment: Alignment.center,
      child: Text(label, style: T.num(Colors.white, size * 0.48).copyWith(shadows: T.textOutline)),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;
  final IconData? icon;
  const Tag(this.text, {super.key, this.color = T.skyLight, this.textColor = T.skyDeep, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: textColor), const SizedBox(width: 4)],
          Text(text.toUpperCase(), style: T.label(textColor).copyWith(fontSize: 11.5)),
        ]),
      );
}

/// Rounded progress bar with a chunky look.
class FatBar extends StatelessWidget {
  final double value;
  final Color color;
  final Color track;
  final double height;
  const FatBar({super.key, required this.value, this.color = T.green, this.track = const Color(0x22000000), this.height = 12});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: track)),
            FractionallySizedBox(
              widthFactor: value.isNaN ? 0 : (value < 0 ? 0 : (value > 1 ? 1 : value)),
              child: Container(
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
                alignment: Alignment.topCenter,
                child: Container(
                  margin: EdgeInsets.only(left: height * 0.4, right: height * 0.4, top: height * 0.18),
                  height: height * 0.22,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.35), borderRadius: BorderRadius.circular(height)),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// Round icon button used in top bars.
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;
  final int badge;
  final String tooltip;
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.color = T.navy, this.size = 44, this.badge = 0, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: () {
          AudioService.instance.play(Sfx.click, volume: 0.6);
          onTap();
        },
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color.withOpacity(0.88),
              borderRadius: BorderRadius.circular(size * 0.32),
              border: Border.all(color: Colors.white.withOpacity(0.2), width: 1.5),
            ),
            child: Icon(icon, color: Colors.white, size: size * 0.58),
          ),
          if (badge > 0) Positioned(right: -6, top: -6, child: CountBadge(count: badge)),
        ]),
      ),
    );
  }
}

String formatInt(int v) {
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return v < 0 ? '-$b' : b.toString();
}

/// 83.456 → "1:23.45"
String formatTime(double? seconds) {
  if (seconds == null) return '--:--';
  final total = seconds < 0 ? 0.0 : seconds;
  final m = total ~/ 60;
  final s = total - m * 60;
  final whole = s.floor();
  final cs = ((s - whole) * 100).floor();
  return '$m:${whole.toString().padLeft(2, '0')}.${cs.toString().padLeft(2, '0')}';
}

void showToast(BuildContext context, String text, {IconData icon = Icons.check_circle_rounded, Color color = T.green}) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(milliseconds: 2200),
      content: Row(children: [Icon(icon, color: color), const SizedBox(width: 10), Expanded(child: Text(text))]),
    ));
}
