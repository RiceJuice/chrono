import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../calendar_card_style_resolver.dart';

/// Studienversion R13: kleine, ruhige Anzeige „Ablaufplan vorhanden“ am Ende
/// der Titelzeile einer Terminkarte in der Tagesliste.
///
/// Symbol, Größe, Abstand und Farbe stehen nur hier, damit die Form an einer
/// Stelle geändert werden kann (anderes Symbol, kurzer Text, Pfeil). Die
/// Anzeige hat keine eigene Tippfläche: Die ganze Karte öffnet den Termin.
class EventScheduleIndicator extends StatelessWidget {
  const EventScheduleIndicator({super.key, required this.cardBackgroundColor});

  /// Kartenfläche, auf der die Anzeige liegt.
  final Color cardBackgroundColor;

  static const String semanticsLabel = 'Ablaufplan vorhanden';
  static const IconData icon = Icons.format_list_bulleted_rounded;
  static const double size = 15;

  /// Abstand zum Ende des Titels.
  static const double gap = 6;

  /// Mindestkontrast zur Kartenfläche (Grafiken, WCAG 1.4.11).
  static const double minContrast = 3;

  /// Gedämpfte Deckkraft, solange der Mindestkontrast hält.
  static const double _mutedOpacity = 0.72;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: gap),
      child: Icon(
        icon,
        size: size,
        color: colorOn(cardBackgroundColor),
        semanticLabel: semanticsLabel,
      ),
    );
  }

  /// Farbe der Anzeige auf [background].
  ///
  /// `onSurfaceVariant` ist in diesem Theme reines Schwarz bzw. Weiß und
  /// erreicht auf farbigen Karten nicht immer 3:1 (z. B. Schwarz auf dem
  /// Termin-Blau nur etwa 2,7:1). Deshalb: dieselbe Grundfarbe wie die
  /// Kartenschrift, so weit gedämpft, wie der Mindestkontrast es erlaubt.
  static Color colorOn(Color background) {
    final surface = background.withValues(alpha: 1);
    final base = CalendarCardStyleResolver.highContrastOnBackground(surface);
    for (var step = 0; step <= 7; step++) {
      final candidate = base.withValues(alpha: _mutedOpacity + step * 0.04);
      if (contrastOn(candidate, surface) >= minContrast) return candidate;
    }
    final opaqueBase = base.withValues(alpha: 1);
    if (contrastOn(opaqueBase, surface) >= minContrast) return opaqueBase;
    final other = opaqueBase.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;
    return contrastOn(other, surface) > contrastOn(opaqueBase, surface)
        ? other
        : opaqueBase;
  }

  /// Kontrastverhältnis von [foreground] (auch halbtransparent) auf der
  /// deckenden Fläche [background].
  static double contrastOn(Color foreground, Color background) {
    final surface = background.withValues(alpha: 1);
    final shown = Color.alphaBlend(foreground, surface);
    final a = shown.computeLuminance();
    final b = surface.computeLuminance();
    return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
  }
}
