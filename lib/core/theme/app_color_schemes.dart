import 'package:flutter/material.dart';

class AppColorSchemes {
  AppColorSchemes._();

  static const accent = Color(0xFFCBBBA0); // primary accent color
  static const darkBackground = Color(0xFF000000);
  static const darkSurface = Color.fromARGB(255, 20, 20, 20);
  static const darkSurfaceContainerLow = Color.fromARGB(255, 12, 12, 12);
  static const darkSurfaceContainer = Color.fromARGB(255, 16, 16, 16);
  static const darkSurfaceContainerHigh = Color.fromARGB(255, 20, 20, 20);
  static const darkSurfaceContainerHighest = Color.fromARGB(255, 32, 32, 32);

  static const lightAccent = Color(0xFF273655);
  static const lightBackground = Color(0xFFFFFFFF);
  static const lightSurfaceContainerLow = Color.fromARGB(255, 235, 235, 235);
  static const lightSurfaceContainer = Color.fromARGB(255, 243, 243, 243);
  static const lightSurfaceContainerHigh = Color.fromARGB(255, 250, 250, 250);
  static const lightSurfaceContainerHighest = Color.fromARGB(
    255,
    228,
    228,
    228,
  );

  static const eventCardDark = Color(0xFF111827);
  // Chrono-Rot fuer destruktive Aktionen (Loeschen, Entfernen). Referenz ist
  // der Button "Konto loeschen". Als Flaeche immer mit [onDestructive].
  static const destructiveFill = Color(0xFF792C3A);
  static const onDestructive = Color(0xFFFFFFFF);
  // Hellere Stufe desselben Farbtons fuer Text und Icons auf dunklen
  // Flaechen; [destructiveFill] haette dort zu wenig Kontrast.
  static const destructiveOnDark = Color(0xFFCB7181);
  static const toastSuccess = Color(0xFF2E7D32);
  static const toastInfo = Color(0xFF1565C0);

  static ColorScheme darkScheme() {
    return const ColorScheme.dark(
      primary: accent,
      secondary: eventCardDark,
      tertiary: accent,
      surface: darkSurface,
      onSurface: Colors.white,
      error: Color(0xFFCF6679),
      onError: Colors.black,
    ).copyWith(
      surfaceContainer: darkSurfaceContainer,
      surfaceContainerLow: darkSurfaceContainerLow,
      surfaceContainerHigh: darkSurfaceContainerHigh,
      surfaceContainerHighest: darkSurfaceContainerHighest,
      tertiaryContainer: eventCardDark,
      surfaceTint: Colors.transparent,
    );
  }

  static ColorScheme lightScheme() {
    return const ColorScheme.light(
      primary: accent,
      secondary: lightAccent,
      tertiary: lightAccent,
      surface: Colors.white,
      onSurface: Colors.black,
      error: Color(0xFFB00020),
      onError: Colors.white,
    ).copyWith(
      surfaceContainer: lightSurfaceContainer,
      surfaceContainerLow: lightSurfaceContainerLow,
      surfaceContainerHigh: lightSurfaceContainerHigh,
      surfaceContainerHighest: lightSurfaceContainerHighest,
      tertiaryContainer: lightSurfaceContainerHighest,
    );
  }
}

/// Einheitliches Chrono-Rot fuer destruktive Aktionen.
extension ChronoDestructiveColors on ColorScheme {
  /// Text- und Iconfarbe fuer Loeschaktionen auf normalen Flaechen.
  Color get destructive => brightness == Brightness.dark
      ? AppColorSchemes.destructiveOnDark
      : AppColorSchemes.destructiveFill;

  /// Flaechenfarbe fuer gefuellte Loeschbuttons.
  Color get destructiveFill => AppColorSchemes.destructiveFill;

  /// Vordergrund auf [destructiveFill].
  Color get onDestructive => AppColorSchemes.onDestructive;
}
