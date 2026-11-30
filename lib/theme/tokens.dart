import 'package:flutter/material.dart';

/// Mega Obby design tokens: bright arcade palette, solid fills, chunky
/// "3D" buttons with a darker bottom edge, rounded cards.
class T {
  // Brand
  static const sky = Color(0xFF2E8BFF);
  static const skyDeep = Color(0xFF1C64C8);
  static const skyLight = Color(0xFFDDF0FF);
  static const bg = Color(0xFF4DB3FF);
  static const bgDeep = Color(0xFF2E8BFF);
  static const navy = Color(0xFF14213D);
  static const navySoft = Color(0xFF1F2F55);
  static const ink = Color(0xFF14213D);
  static const ink2 = Color(0xFF4A5878);
  static const muted = Color(0xFF8A96AD);
  static const line = Color(0xFFE3E9F3);
  static const card = Color(0xFFFFFFFF);
  static const cardAlt = Color(0xFFF3F7FC);

  // Button colours (face, edge)
  static const green = Color(0xFF3CC13B);
  static const greenEdge = Color(0xFF248F23);
  static const blue = Color(0xFF2E8BFF);
  static const blueEdge = Color(0xFF1C5FB8);
  static const orange = Color(0xFFFF9F1C);
  static const orangeEdge = Color(0xFFCC7300);
  static const purple = Color(0xFF8E44EC);
  static const purpleEdge = Color(0xFF6326B0);
  static const yellow = Color(0xFFFFD23F);
  static const yellowEdge = Color(0xFFD9A400);
  static const red = Color(0xFFFF4757);
  static const redEdge = Color(0xFFC92A3A);
  static const pink = Color(0xFFFF7AB6);
  static const teal = Color(0xFF00C2B8);
  static const grey = Color(0xFFB7C1D3);
  static const greyEdge = Color(0xFF8995AB);

  static const gold = Color(0xFFFFC233);
  static const silver = Color(0xFFC9D2E0);
  static const bronze = Color(0xFFE08E4F);
  static const coin = Color(0xFFFFD23F);
  static const gem = Color(0xFFB07CFF);

  static const radius = 18.0;
  static const radiusLg = 26.0;

  static const display = 'Lilita';
  static const body = 'Fredoka';

  static TextStyle h1([Color c = Colors.white]) => TextStyle(fontFamily: display, fontSize: 34, color: c, height: 1.05, letterSpacing: 0.5);
  static TextStyle h2([Color c = ink]) => TextStyle(fontFamily: display, fontSize: 24, color: c, height: 1.1, letterSpacing: 0.3);
  static TextStyle h3([Color c = ink]) => TextStyle(fontFamily: display, fontSize: 18, color: c, height: 1.15, letterSpacing: 0.2);
  static TextStyle num([Color c = Colors.white, double size = 18]) => TextStyle(fontFamily: display, fontSize: size, color: c, letterSpacing: 0.4);
  static TextStyle bodyStyle([Color c = ink, double size = 15, FontWeight w = FontWeight.w500]) =>
      TextStyle(fontFamily: body, fontSize: size, color: c, fontWeight: w, height: 1.3);
  static TextStyle label([Color c = ink2]) => TextStyle(fontFamily: body, fontSize: 12.5, color: c, fontWeight: FontWeight.w700, letterSpacing: 0.6);

  /// Outline shadow that makes white display text pop on bright backgrounds.
  static const List<Shadow> textOutline = [
    Shadow(color: Color(0x66000000), offset: Offset(0, 2), blurRadius: 0),
    Shadow(color: Color(0x33000000), offset: Offset(0, 3), blurRadius: 6),
  ];
}

Color medalColor(int stars) => switch (stars) {
      3 => T.gold,
      2 => T.silver,
      1 => T.bronze,
      _ => T.grey,
    };
