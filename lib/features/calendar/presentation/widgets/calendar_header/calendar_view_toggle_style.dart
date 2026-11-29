import 'package:flutter/material.dart';

/// Farben des Tag/Woche-Umschalters (Spur, gewählter Abschnitt, Rand).
///
/// Alle Werte sind so gewählt, dass Spur gegen Umgebung und gewählter
/// Abschnitt gegen Spur in hellem und dunklem Thema mindestens 3:1 Kontrast
/// haben (WCAG 1.4.11). Das Dropdown am Monatstitel nutzt dieselben Farben.
@immutable
class CalendarViewToggleStyle {
  const CalendarViewToggleStyle._({
    required this.surround,
    required this.track,
    required this.thumb,
    required this.selectedForeground,
    required this.unselectedForeground,
    required this.selectedTileFill,
    required this.selectedTileBorder,
  });

  factory CalendarViewToggleStyle.of(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final surround = scheme.surfaceContainer;
    Color blend(double alpha) =>
        Color.alphaBlend(scheme.onSurface.withValues(alpha: alpha), surround);

    final track = blend(isDark ? 0.34 : 0.44);
    final thumb = isDark ? blend(0.77) : scheme.surface;
    final thumbIsLight =
        ThemeData.estimateBrightnessForColor(thumb) == Brightness.light;

    return CalendarViewToggleStyle._(
      surround: surround,
      track: track,
      thumb: thumb,
      selectedForeground: thumbIsLight ? Colors.black : Colors.white,
      unselectedForeground: scheme.onSurface,
      selectedTileFill: scheme.surfaceContainerHighest,
      selectedTileBorder: blend(0.5),
    );
  }

  /// Hintergrund rund um den Umschalter (Header).
  final Color surround;

  /// Spur des Segmentschalters.
  final Color track;

  /// Gewählter Abschnitt des Segmentschalters.
  final Color thumb;

  /// Schrift auf dem gewählten Abschnitt.
  final Color selectedForeground;

  /// Schrift auf der Spur.
  final Color unselectedForeground;

  /// Fläche des gewählten Eintrags im Menü.
  final Color selectedTileFill;

  /// 1-dp-Rand des gewählten Eintrags im Menü.
  final Color selectedTileBorder;

  /// Eckenradius der Einträge im Menü.
  static const double tileRadius = 12;
}
