import 'package:flutter/material.dart';

import 'package:chronoapp/core/theme/theme_tokens.dart';

class CalendarPresentationTheme {
  CalendarPresentationTheme._();

  static Color todayAccentColor(BuildContext context) {
    return Theme.of(context).colorScheme.error;
  }

  static TextStyle? todayHeaderTextStyle(
    BuildContext context,
    TextStyle? baseStyle,
  ) {
    return baseStyle?.copyWith(
      color: todayAccentColor(context),
      fontWeight: FontWeight.w700,
    );
  }

  static TextStyle? pastHeaderTextStyle(
    BuildContext context,
    TextStyle? baseStyle,
  ) {
    return baseStyle?.copyWith(color: pastTextColor(context));
  }

  /// Rot für ausgefallene Termine; auf dunklen Kartenflächen aufgehellt.
  static Color cancelledTextColor(
    BuildContext context, {
    required bool onDarkBackground,
  }) {
    final error = Theme.of(context).colorScheme.error;
    if (!onDarkBackground) return error;
    return HSLColor.fromColor(error).withLightness(0.7).toColor();
  }

  /// Titelstil ausgefallener Termine: rot und durchgestrichen.
  static TextStyle? cancelledTitleStyle(
    BuildContext context,
    TextStyle? baseStyle,
  ) {
    final textColor =
        baseStyle?.color ?? Theme.of(context).colorScheme.onSurface;
    return baseStyle?.copyWith(
      color: cancelledTextColor(
        context,
        onDarkBackground:
            ThemeData.estimateBrightnessForColor(textColor) == Brightness.light,
      ),
      decoration: TextDecoration.lineThrough,
    );
  }

  /// Vorlesetext für den Titel; nennt den Ausfall ausdrücklich, weil Farbe und
  /// Strich nicht vorgelesen werden. `null` heißt: Titel unverändert vorlesen.
  static String? cancelledTitleSemantics(
    String title, {
    required bool isCancelled,
  }) => isCancelled ? '$title, fällt aus' : null;

  static Color pastTextColor(BuildContext context) {
    return Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.58);
  }

  static Color pastMutedTextColor(BuildContext context) {
    return Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.46);
  }

  static Color dimmedSurface(BuildContext context, Color base) {
    final overlay = Theme.of(
      context,
    ).colorScheme.surface.withValues(alpha: 0.5);
    return Color.alphaBlend(overlay, base);
  }

  /// Hervorgehobener Text eines Schultermins (Fach oder Art) auf der Karte.
  ///
  /// Das Marken-Beige ist auf hellen Kartenflächen nicht lesbar, dort gilt die
  /// normale Textfarbe.
  static Color assessmentTextColor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return scheme.brightness == Brightness.dark
        ? scheme.primary
        : scheme.onSurface;
  }

  /// Hintergrundfarbe für die farbigen Kalender-Karten über einer neutralen Surface.
  ///
  /// Motivation: In Dark-Mode wirken fixe Alpha-Overlays mit Akzentfarben oft
  /// “zu bunt”. Große UI-Stylesystems lösen das über semantische Rollen und
  /// passende Overlay-Stärken pro Theme (Light/Dark).
  static Color lessonCardBackgroundColor(BuildContext context, Color accent) {
    final scheme = Theme.of(context).colorScheme;
    final overlayAlpha = scheme.brightness == Brightness.dark
        ? AppOpacity.low * 0.5
        : AppOpacity.low;
    return Color.alphaBlend(
      accent.withValues(alpha: overlayAlpha),
      scheme.surfaceContainerHigh,
    );
  }

  static Color holidayBlue(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return scheme.brightness == Brightness.dark
        ? const Color(0xFF5B8FD8)
        : const Color(0xFF29509E);
  }

  static Color vacationRangeFill(BuildContext context) {
    return vacationRangeBarColor(context);
  }

  /// Neutraler Balken fuer Ferienbereiche im Kalenderkopf.
  ///
  /// `onSurface` leicht ueber den Kopf-Hintergrund (`surfaceContainer`)
  /// gelegt: deutlich vom Hintergrund abgesetzt (hell etwa 1,3:1, dunkel
  /// etwa 1,6:1), die Tageszahlen darauf bleiben gut lesbar.
  static Color vacationRangeBarColor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    return Color.alphaBlend(
      scheme.onSurface.withValues(alpha: isDark ? 0.15 : 0.12),
      scheme.surfaceContainer,
    );
  }
}
