import 'package:flutter/material.dart';

/// PARIVARTAN visual design tokens (warm orange, forest green, white, charcoal).
/// Exact hex tokens remain provisional until finalized in docs/PRD.md OD-17.
abstract final class ParivartanColors {
  static const Color warmOrange = Color(0xFFD96B27);
  static const Color warmOrangeTint = Color(0xFFFDF1E8);
  static const Color forestGreen = Color(0xFF1E4D3B);
  static const Color forestGreenTint = Color(0xFFEAF2EE);
  static const Color charcoal = Color(0xFF1F2421);
  static const Color mutedText = Color(0xFF5A625D);
  static const Color surface = Color(0xFFF8F7F4);
  static const Color border = Color(0xFFE3E6E2);
  static const Color white = Color(0xFFFFFFFF);
  static const Color errorRed = Color(0xFFB3261E);
}

ThemeData buildParivartanTheme() {
  const colorScheme = ColorScheme.light(
    primary: ParivartanColors.forestGreen,
    onPrimary: ParivartanColors.white,
    secondary: ParivartanColors.warmOrange,
    onSecondary: ParivartanColors.white,
    surface: ParivartanColors.white,
    onSurface: ParivartanColors.charcoal,
    error: ParivartanColors.errorRed,
    onError: ParivartanColors.white,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: ParivartanColors.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: ParivartanColors.white,
      foregroundColor: ParivartanColors.charcoal,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: ParivartanColors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: ParivartanColors.border),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: ParivartanColors.forestGreen,
        foregroundColor: ParivartanColors.white,
        minimumSize: const Size.fromHeight(48),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
  );
}
