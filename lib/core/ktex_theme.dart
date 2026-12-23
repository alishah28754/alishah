import 'package:flutter/material.dart';
import 'package:ktex_home/core/app_colors.dart';

/// App-wide light theme matching ktexstore.com (Option A "Boutique"):
/// cream background, chocolate app bar, dark-gold buttons,
/// Playfair Display headings and Inter body text.
class KtexTheme {
  KtexTheme._();

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: kFont,
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.chocolate,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.chocolate,
      onPrimary: AppColors.card,
      secondary: AppColors.goldDark,
      onSecondary: AppColors.card,
      tertiary: AppColors.gold,
      surface: AppColors.card,
      onSurface: AppColors.ink,
      error: AppColors.saleRed,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
    );

    TextStyle? serif(TextStyle? s) =>
        s?.copyWith(fontFamily: kSerifFont, fontWeight: FontWeight.w700, color: AppColors.ink);

    final text = base.textTheme
        .apply(bodyColor: AppColors.ink, displayColor: AppColors.ink)
        .copyWith(
          displayLarge: serif(base.textTheme.displayLarge),
          displayMedium: serif(base.textTheme.displayMedium),
          displaySmall: serif(base.textTheme.displaySmall),
          headlineLarge: serif(base.textTheme.headlineLarge),
          headlineMedium: serif(base.textTheme.headlineMedium),
          headlineSmall: serif(base.textTheme.headlineSmall),
        );

    final rounded12 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      textTheme: text,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.chocolate,
        foregroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: kSerifFont,
          fontWeight: FontWeight.w700,
          fontSize: 20,
          letterSpacing: 2.4,
          color: AppColors.card,
        ),
        iconTheme: IconThemeData(color: AppColors.card),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.goldDark,
          foregroundColor: AppColors.card,
          elevation: 0,
          minimumSize: const Size(64, 50),
          shape: rounded12,
          textStyle: const TextStyle(
            fontFamily: kFont,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 0.6,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.goldDark,
          foregroundColor: AppColors.card,
          minimumSize: const Size(64, 50),
          shape: rounded12,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.ink, width: 1.5),
          minimumSize: const Size(64, 50),
          shape: rounded12,
          textStyle: const TextStyle(
            fontFamily: kFont,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 0.6,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.goldDark,
          textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.outline),
        labelStyle: const TextStyle(color: AppColors.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.chocolate, width: 1.5),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.card,
        selectedColor: AppColors.chocolate,
        side: const BorderSide(color: AppColors.outlineVariant),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(fontFamily: kFont, color: AppColors.ink, fontWeight: FontWeight.w500),
        secondaryLabelStyle: const TextStyle(fontFamily: kFont, color: AppColors.card, fontWeight: FontWeight.w600),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.card,
        selectedItemColor: AppColors.chocolate,
        unselectedItemColor: AppColors.outline,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.chocolateDark,
        contentTextStyle: TextStyle(fontFamily: kFont, color: AppColors.card),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.goldDark),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? AppColors.chocolate : AppColors.outline,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? AppColors.chocolate : null,
        ),
      ),
    );
  }
}
