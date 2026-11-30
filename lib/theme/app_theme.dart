import 'package:flutter/material.dart';

import 'tokens.dart';

class AppTheme {
  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(seedColor: T.sky, brightness: Brightness.light).copyWith(
      primary: T.sky,
      secondary: T.green,
      surface: T.card,
      error: T.red,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: T.body, scaffoldBackgroundColor: T.bg);
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: T.ink, displayColor: T.ink, fontFamily: T.body),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: T.navy,
        contentTextStyle: T.bodyStyle(Colors.white, 15, FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: T.sky,
        inactiveTrackColor: T.line,
        thumbColor: T.sky,
        trackHeight: 6,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? T.green : T.grey),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: T.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusLg))),
      ),
    );
  }
}
