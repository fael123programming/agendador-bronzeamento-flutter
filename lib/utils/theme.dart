import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

ThemeData bronzeTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff9a571b),
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ).copyWith(
        primary: dark ? const Color(0xffecc170) : const Color(0xff4a1d0b),
        onPrimary: dark ? const Color(0xff381506) : Colors.white,
        primaryContainer: dark
            ? const Color(0xff5c3010)
            : const Color(0xfff4dec0),
        onPrimaryContainer: dark
            ? const Color(0xfffbe7c8)
            : const Color(0xff411809),
        secondary: dark ? const Color(0xffd7a465) : const Color(0xff6b3812),
        secondaryContainer: dark
            ? const Color(0xff422413)
            : const Color(0xfff5e6d3),
        onSecondaryContainer: dark
            ? const Color(0xfff5dcb9)
            : const Color(0xff411809),
        tertiary: dark ? const Color(0xffc78a52) : const Color(0xffa86719),
        onTertiary: dark ? const Color(0xff381506) : Colors.white,
        surface: dark ? const Color(0xff19110c) : const Color(0xfffcf6ee),
        surfaceContainerLow: dark
            ? const Color(0xff251a13)
            : const Color(0xfffffdf9),
        surfaceContainerHighest: dark
            ? const Color(0xff3c2a1e)
            : const Color(0xffeedecc),
        onSurface: dark ? const Color(0xfff7ede3) : const Color(0xff311408),
        onSurfaceVariant: dark
            ? const Color(0xffcdb7a4)
            : const Color(0xff6d4e3a),
        outlineVariant: dark
            ? const Color(0xff4c3627)
            : const Color(0xffe2ceb6),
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
