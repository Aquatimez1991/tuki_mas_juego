import 'package:flutter/material.dart';

/// Mismos colores que Tuki Tuki, para que resulte conocido.
abstract final class AppTheme {
  static const ink = Color(0xFF20332F);
  static const accent = Color(0xFF245E55);
  static const surface = Color(0xFFF3F6F2);
  static const bar = Color(0xFFE8EFE6);
  static const outline = Color(0xFFABB9AE);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: surface,
    // Sin ondas al tocar: el cambio está en la escena.
    splashFactory: NoSplash.splashFactory,
    colorScheme: ColorScheme.fromSeed(seedColor: accent).copyWith(
      primary: accent,
      onPrimary: Colors.white,
      surface: const Color(0xFFFCFDFB),
      onSurface: ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
  );
}
