import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

ThemeData bronzeTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xffb83f4a),
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ).copyWith(
        primary: dark ? const Color(0xffffb3a9) : const Color(0xffa22d42),
        onPrimary: dark ? const Color(0xff62001d) : Colors.white,
        primaryContainer: dark
            ? const Color(0xff782637)
            : const Color(0xffffdad5),
        onPrimaryContainer: dark
            ? const Color(0xffffdad5)
            : const Color(0xff77182e),
        secondaryContainer: dark
            ? const Color(0xff593720)
            : const Color(0xffffe4c6),
        onSecondaryContainer: dark
            ? const Color(0xffffdebd)
            : const Color(0xff663714),
        surface: dark ? const Color(0xff191516) : const Color(0xfffff8f5),
        surfaceContainerLow: dark ? const Color(0xff282022) : Colors.white,
        tertiary: dark ? const Color(0xff8ed5c4) : const Color(0xff14695e),
      );
  final base = ThemeData(useMaterial3: true, colorScheme: colors);
  final text = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: text.headlineSmall?.copyWith(
        fontSize: 23,
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: colors.primaryContainer,
      backgroundColor: colors.surfaceContainerLow,
      height: 76,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(
        text.labelMedium?.copyWith(fontSize: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      errorMaxLines: 3,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      elevation: 3,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant.withValues(alpha: 0.55),
      space: 1,
    ),
    bottomSheetTheme: const BottomSheetThemeData(showDragHandle: true),
  );
}
