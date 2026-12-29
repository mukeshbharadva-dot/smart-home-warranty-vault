import 'package:flutter/material.dart';

/// Semantic color tokens for warranty status pills & timeline indicators.
@immutable
class WarrantyStatusColors extends ThemeExtension<WarrantyStatusColors> {
  const WarrantyStatusColors({
    required this.activeFg,
    required this.activeBg,
    required this.amcFg,
    required this.amcBg,
    required this.expiringFg,
    required this.expiringBg,
    required this.expiredFg,
    required this.expiredBg,
  });

  final Color activeFg;
  final Color activeBg;
  final Color amcFg;
  final Color amcBg;
  final Color expiringFg;
  final Color expiringBg;
  final Color expiredFg;
  final Color expiredBg;

  static const light = WarrantyStatusColors(
    activeFg: Color(0xFF15803D),
    activeBg: Color(0xFFDCFCE7),
    amcFg: Color(0xFF1D4ED8),
    amcBg: Color(0xFFDBEAFE),
    expiringFg: Color(0xFFB45309),
    expiringBg: Color(0xFFFEF3C7),
    expiredFg: Color(0xFFBE123C),
    expiredBg: Color(0xFFFFE4E6),
  );

  static const dark = WarrantyStatusColors(
    activeFg: Color(0xFF4ADE80),
    activeBg: Color(0xFF14532D),
    amcFg: Color(0xFF60A5FA),
    amcBg: Color(0xFF1E3A8A),
    expiringFg: Color(0xFFFBBF24),
    expiringBg: Color(0xFF78350F),
    expiredFg: Color(0xFFFB7185),
    expiredBg: Color(0xFF881337),
  );

  @override
  WarrantyStatusColors copyWith({
    Color? activeFg,
    Color? activeBg,
    Color? amcFg,
    Color? amcBg,
    Color? expiringFg,
    Color? expiringBg,
    Color? expiredFg,
    Color? expiredBg,
  }) {
    return WarrantyStatusColors(
      activeFg: activeFg ?? this.activeFg,
      activeBg: activeBg ?? this.activeBg,
      amcFg: amcFg ?? this.amcFg,
      amcBg: amcBg ?? this.amcBg,
      expiringFg: expiringFg ?? this.expiringFg,
      expiringBg: expiringBg ?? this.expiringBg,
      expiredFg: expiredFg ?? this.expiredFg,
      expiredBg: expiredBg ?? this.expiredBg,
    );
  }

  @override
  WarrantyStatusColors lerp(
    covariant ThemeExtension<WarrantyStatusColors>? other,
    double t,
  ) {
    if (other is! WarrantyStatusColors) return this;
    return WarrantyStatusColors(
      activeFg: Color.lerp(activeFg, other.activeFg, t)!,
      activeBg: Color.lerp(activeBg, other.activeBg, t)!,
      amcFg: Color.lerp(amcFg, other.amcFg, t)!,
      amcBg: Color.lerp(amcBg, other.amcBg, t)!,
      expiringFg: Color.lerp(expiringFg, other.expiringFg, t)!,
      expiringBg: Color.lerp(expiringBg, other.expiringBg, t)!,
      expiredFg: Color.lerp(expiredFg, other.expiredFg, t)!,
      expiredBg: Color.lerp(expiredBg, other.expiredBg, t)!,
    );
  }
}

class AppTheme {
  AppTheme._();

  // Calm Teal & Slate palette
  static const Color tealPrimaryLight = Color(0xFF0F766E);
  static const Color tealContainerLight = Color(0xFFCCFBF1);
  static const Color slateSecondaryLight = Color(0xFF334155);
  static const Color slateBgLight = Color(0xFFF8FAFC);
  static const Color slateBorderLight = Color(0xFFE2E8F0);

  static const Color tealPrimaryDark = Color(0xFF2DD4BF);
  static const Color tealContainerDark = Color(0xFF134E4A);
  static const Color slateBgDark = Color(0xFF0F172A);
  static const Color slateSurfaceDark = Color(0xFF1E293B);
  static const Color slateBorderDark = Color(0xFF334155);

  static ThemeData lightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: tealPrimaryLight,
      brightness: Brightness.light,
      primary: tealPrimaryLight,
      onPrimary: Colors.white,
      primaryContainer: tealContainerLight,
      onPrimaryContainer: const Color(0xFF115E59),
      secondary: slateSecondaryLight,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFE2E8F0),
      onSecondaryContainer: const Color(0xFF0F172A),
      surface: Colors.white,
      onSurface: const Color(0xFF0F172A),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF8FAFC),
      surfaceContainer: const Color(0xFFF1F5F9),
      surfaceContainerHigh: const Color(0xFFE2E8F0),
      outline: const Color(0xFF94A3B8),
      outlineVariant: slateBorderLight,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: slateBgLight,
      extensions: const [WarrantyStatusColors.light],
      appBarTheme: AppBarTheme(
        backgroundColor: slateBgLight,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: tealPrimaryLight,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Color(0xFF0F172A),
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: slateBorderLight, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: slateBorderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: slateBorderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: tealPrimaryLight, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: tealContainerLight,
        side: const BorderSide(color: slateBorderLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: tealContainerLight,
        elevation: 2,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? tealPrimaryLight : const Color(0xFF64748B),
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: slateBorderLight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
    );
  }

  static ThemeData darkTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: tealPrimaryDark,
      brightness: Brightness.dark,
      primary: tealPrimaryDark,
      onPrimary: const Color(0xFF042F2E),
      primaryContainer: tealContainerDark,
      onPrimaryContainer: const Color(0xFF99F6E4),
      secondary: const Color(0xFF94A3B8),
      onSecondary: const Color(0xFF0F172A),
      secondaryContainer: const Color(0xFF334155),
      onSecondaryContainer: const Color(0xFFE2E8F0),
      surface: slateSurfaceDark,
      onSurface: const Color(0xFFF1F5F9),
      surfaceContainerLowest: slateBgDark,
      surfaceContainerLow: const Color(0xFF162033),
      surfaceContainer: slateSurfaceDark,
      surfaceContainerHigh: const Color(0xFF273549),
      outline: const Color(0xFF64748B),
      outlineVariant: slateBorderDark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: slateBgDark,
      extensions: const [WarrantyStatusColors.dark],
      appBarTheme: AppBarTheme(
        backgroundColor: slateBgDark,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: tealPrimaryDark,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Color(0xFFF1F5F9),
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: slateSurfaceDark,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: slateBorderDark, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: slateSurfaceDark,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: slateBorderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: slateBorderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: tealPrimaryDark, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: slateSurfaceDark,
        selectedColor: tealContainerDark,
        side: const BorderSide(color: slateBorderDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: slateSurfaceDark,
        indicatorColor: tealContainerDark,
        elevation: 2,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? tealPrimaryDark : const Color(0xFF94A3B8),
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: slateBorderDark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
    );
  }
}
