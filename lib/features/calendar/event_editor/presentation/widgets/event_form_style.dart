import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Apple-Look (gruppierte Listen, Cupertino-Felder) auf iPhone, iPad und Mac.
bool eventFormUsesCupertino(BuildContext context) {
  final platform = Theme.of(context).platform;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
}

/// Native Pull-down-Menues (UIMenu) ab iOS/macOS 26.
bool eventFormUsesNativeMenus(BuildContext context) {
  if (kIsWeb) return false;
  final isApple =
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  return isApple && PlatformVersion.shouldUseNativeGlass;
}

/// Grosse Displays (iPad, Mac): Formular als zentriertes Form-Sheet.
bool eventFormUsesFormSheet(BuildContext context) {
  return MediaQuery.sizeOf(context).shortestSide >= 600;
}

/// Maximale Inhaltsbreite, damit Zeilen auf breiten Displays lesbar bleiben.
const double kEventFormMaxContentWidth = 640;

/// Chrono-Akzentfarbe fuer Schrift, Symbole und aktive Auswahl.
Color eventFormTint(BuildContext context) {
  final theme = Theme.of(context);
  return theme.brightness == Brightness.dark
      ? theme.colorScheme.primary
      : theme.colorScheme.secondary;
}

/// Hintergrund des Formulars (iOS: systemGroupedBackground).
Color eventFormBackground(BuildContext context) {
  if (eventFormUsesCupertino(context)) {
    return CupertinoColors.systemGroupedBackground.resolveFrom(context);
  }
  return Theme.of(context).colorScheme.surfaceContainer;
}

/// Hintergrund einer Gruppe (iOS: secondarySystemGroupedBackground).
Color eventFormGroupBackground(BuildContext context) {
  if (eventFormUsesCupertino(context)) {
    return CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
      context,
    );
  }
  return Theme.of(context).colorScheme.surfaceContainerHigh;
}

/// Sekundaere Beschriftung (Werte, Platzhalter, Abschnittstitel).
Color eventFormSecondaryLabel(BuildContext context) {
  if (eventFormUsesCupertino(context)) {
    return CupertinoColors.secondaryLabel.resolveFrom(context);
  }
  return Theme.of(context).colorScheme.onSurfaceVariant;
}

/// Primaere Beschriftung.
Color eventFormLabel(BuildContext context) {
  if (eventFormUsesCupertino(context)) {
    return CupertinoColors.label.resolveFrom(context);
  }
  return Theme.of(context).colorScheme.onSurface;
}

/// Fuellung fuer Datum-/Uhrzeit-Schaltflaechen (iOS: tertiarySystemFill).
Color eventFormFill(BuildContext context) {
  if (eventFormUsesCupertino(context)) {
    return CupertinoColors.tertiarySystemFill.resolveFrom(context);
  }
  return Theme.of(context).colorScheme.surfaceContainerHighest;
}

/// Zeilen-Text im Stil von iOS `body` (17 pt).
TextStyle eventFormBodyStyle(BuildContext context) {
  final base = Theme.of(context).textTheme.bodyLarge ?? const TextStyle();
  return base.copyWith(
    fontSize: 17,
    height: 1.29,
    letterSpacing: -0.41,
    color: eventFormLabel(context),
  );
}

/// Setzt Cursor, Auswahl und Cupertino-Primaerfarbe auf das Chrono-Blau.
class EventFormTheme extends StatelessWidget {
  const EventFormTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tint = eventFormTint(context);
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: tint,
          selectionHandleColor: tint,
          selectionColor: tint.withValues(alpha: 0.3),
        ),
      ),
      child: CupertinoTheme(
        data: CupertinoTheme.of(context).copyWith(primaryColor: tint),
        child: child,
      ),
    );
  }
}
