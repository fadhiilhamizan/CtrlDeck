/// Cyberpunk / mechanical theme — dark, neon, monospace.
library;

import 'package:flutter/material.dart';

abstract final class CtrlColors {
  static const bg = Color(0xFF0A0E14);
  static const panel = Color(0xFF11161F);
  static const line = Color(0xFF1E2633);
  static const cyan = Color(0xFF00E5FF);
  static const magenta = Color(0xFFFF2E88);
  static const green = Color(0xFF3DFFA8);
  static const red = Color(0xFFFF4D5E);
  static const yellow = Color(0xFFF5D90A);
  static const text = Color(0xFFE6EDF3);
  static const dim = Color(0xFF8B949E);

  /// Neon swatches offered in the button editor.
  static const swatches = <Color>[
    Color(0xFF101826),
    Color(0xFF1A0F1E),
    Color(0xFF0F1E1A),
    Color(0xFF161B22),
    cyan,
    magenta,
    green,
    yellow,
  ];
}

Color colorFromHex(String? hex, {Color fallback = CtrlColors.panel}) {
  if (hex == null) return fallback;
  var h = hex.replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  final value = int.tryParse(h, radix: 16);
  return value == null ? fallback : Color(value);
}

String hexFromColor(Color c) =>
    '#${c.value.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

ThemeData buildCtrlTheme() {
  const mono = 'monospace';
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: CtrlColors.bg,
    fontFamily: mono,
    colorScheme: const ColorScheme.dark(
      primary: CtrlColors.cyan,
      secondary: CtrlColors.magenta,
      surface: CtrlColors.panel,
      error: CtrlColors.red,
    ),
  );

  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: mono,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: 3,
        color: CtrlColors.text,
      ),
    ),
    tabBarTheme: base.tabBarTheme.copyWith(
      labelColor: CtrlColors.cyan,
      unselectedLabelColor: CtrlColors.dim,
      indicatorColor: CtrlColors.cyan,
      labelStyle: const TextStyle(
        fontFamily: mono,
        fontWeight: FontWeight.w700,
        letterSpacing: 2,
        fontSize: 12,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CtrlColors.bg,
      labelStyle: const TextStyle(color: CtrlColors.dim, letterSpacing: 1),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CtrlColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CtrlColors.cyan),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: CtrlColors.panel,
      contentTextStyle: TextStyle(fontFamily: mono, color: CtrlColors.text),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
