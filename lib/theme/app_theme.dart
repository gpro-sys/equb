/// Finance-native visual system: parchment ledger, forest ink, gold accents.
library;

import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static const String displayFont = 'Display';
  static const String bodyFont = 'Ethiopic';

  /// Ethiopic glyphs are not in the condensed display face, so translated
  /// titles fall back to Noto Sans Ethiopic instead of showing boxes.
  static const List<String> displayFallback = <String>[bodyFont];

  // Light ledger palette
  static const Color ink = Color(0xFF17231D);
  static const Color forest = Color(0xFF0F5132);
  static const Color forestDeep = Color(0xFF093A24);
  static const Color moss = Color(0xFF2F7D5B);
  static const Color gold = Color(0xFFB7791F);
  static const Color goldSoft = Color(0xFFF1DCA8);
  static const Color clay = Color(0xFFB5472B);
  static const Color parchment = Color(0xFFF6F1E7);
  static const Color paper = Color(0xFFFFFCF5);
  static const Color muted = Color(0xFF64736A);
  static const Color line = Color(0xFFE2D9C8);
  static const Color paidTint = Color(0xFFE4F2E9);
  static const Color lateTint = Color(0xFFF9E6E1);

  // Dark ledger palette
  static const Color night = Color(0xFF0B1713);
  static const Color nightSurface = Color(0xFF12231D);
  static const Color nightRaised = Color(0xFF1A3128);
  static const Color nightLine = Color(0xFF2D4339);
  static const Color nightInk = Color(0xFFE8F1EC);
  static const Color nightMuted = Color(0xFF9CB0A5);
  static const Color mint = Color(0xFF71D6A6);

  // Built once: a stable ThemeData instance means MaterialApp only animates
  // when the user actually switches light/dark, not on every state change.
  static final ThemeData _light = _buildLight();
  static final ThemeData _dark = _buildDark();

  static ThemeData light() => _light;

  static ThemeData dark() => _dark;

  static ThemeData _buildLight() {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: forest,
      brightness: Brightness.light,
      primary: forest,
      onPrimary: Colors.white,
      secondary: gold,
      onSecondary: Colors.white,
      tertiary: clay,
      surface: paper,
    );
    return _base(scheme).copyWith(
      scaffoldBackgroundColor: parchment,
      appBarTheme: const AppBarTheme(
        backgroundColor: parchment,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontFamilyFallback: displayFallback,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: ink,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: paper,
        indicatorColor: goldSoft,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll<TextStyle>(
          TextStyle(
            fontFamily: bodyFont,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? forest : muted,
          ),
        ),
      ),
    );
  }

  static ThemeData _buildDark() {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: mint,
      brightness: Brightness.dark,
      primary: mint,
      onPrimary: const Color(0xFF052A1A),
      secondary: const Color(0xFFE3B65A),
      onSecondary: const Color(0xFF2A1A00),
      tertiary: const Color(0xFFE79276),
      surface: nightSurface,
    );
    return _base(scheme).copyWith(
      scaffoldBackgroundColor: night,
      appBarTheme: const AppBarTheme(
        backgroundColor: night,
        foregroundColor: nightInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontFamilyFallback: displayFallback,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: nightInk,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: nightSurface,
        indicatorColor: const Color(0xFF24473A),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelTextStyle: const WidgetStatePropertyAll<TextStyle>(
          TextStyle(
            fontFamily: bodyFont,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: nightInk,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? mint : nightMuted,
          ),
        ),
      ),
    );
  }

  static ThemeData _base(ColorScheme scheme) {
    final bool dark = scheme.brightness == Brightness.dark;
    final Color outline = dark ? nightLine : line;
    final Color cardColor = dark ? nightSurface : paper;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: bodyFont,
      splashFactory: InkSparkle.splashFactory,
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardColor,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: outline),
        ),
      ),
      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          backgroundColor: dark ? mint : forest,
          foregroundColor: dark ? const Color(0xFF052A1A) : Colors.white,
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          foregroundColor: dark ? mint : forest,
          side: BorderSide(color: dark ? nightLine : line, width: 1.2),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: dark ? mint : forest,
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: dark ? mint : forest,
        foregroundColor: dark ? const Color(0xFF052A1A) : Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? nightRaised : paper,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: TextStyle(color: dark ? nightMuted : muted),
        labelStyle: TextStyle(color: dark ? nightMuted : muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: dark ? mint : forest, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: dark ? nightRaised : const Color(0xFFEEE6D7),
        side: BorderSide(color: outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: dark ? nightInk : ink,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? nightRaised : ink,
        contentTextStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 13,
          color: dark ? nightInk : paper,
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll<TextStyle>(
            TextStyle(
              fontFamily: bodyFont,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
          side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: outline)),
        ),
      ),
    );
  }

  static TextStyle moneyStyle({
    required BuildContext context,
    double size = 30,
    FontWeight weight = FontWeight.w700,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontFamilyFallback: displayFallback,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: 0.1,
      height: 1.05,
      color: color ?? Theme.of(context).colorScheme.onSurface,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  static Color paidTintFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF173A2A)
      : paidTint;

  static Color lateTintFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF3A211C)
      : lateTint;
}
