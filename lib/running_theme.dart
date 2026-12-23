import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// GPS Running's own visual identity: graphite, mint and high-contrast type.
abstract final class RunningTheme {
  static const background = Color(0xFF0B1417);
  static const surface = Color(0xFF142327);
  static const elevatedSurface = Color(0xFF1D3034);
  static const accent = Color(0xFF73E6B2);
  static const ink = Color(0xFFEAF3F0);
  static const muted = Color(0xFFA4B9B8);
  static const outline = Color(0xFF34494B);
  static const warning = Color(0xFFFFD27A);

  static final ThemeData dark = _build();

  static ThemeData _build() {
    final colors = ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark)
        .copyWith(
      primary: accent,
      onPrimary: background,
      surface: surface,
      surfaceContainerHighest: elevatedSurface,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: outline,
      outlineVariant: outline,
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(color: ink, fontSize: 21, fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: outline),
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent, foregroundColor: background,
          disabledBackgroundColor: elevatedSurface, disabledForegroundColor: muted,
          minimumSize: const Size(48, 52), shape: shape, elevation: 0,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48), shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48), shape: shape,
          side: const BorderSide(color: outline),
        ),
      ),
      dividerTheme: const DividerThemeData(color: outline),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: accent, linearTrackColor: elevatedSurface,
      ),
    );
  }

  static const metricNumbers = [FontFeature.tabularFigures()];
}
