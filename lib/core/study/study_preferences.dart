import 'package:shared_preferences/shared_preferences.dart';

/// Präfix der gespeicherten Werte des früheren Variantenschalters (R00a),
/// z. B. `study_variant_nav`. Seit R01a gilt fest A + D.
const String kLegacyStudyVariantPrefix = 'study_variant_';

/// Entfernt gespeicherte Werte des früheren Variantenschalters.
///
/// Wird beim App-Start aufgerufen. Fehler werden geschluckt: Alte Werte haben
/// keine Wirkung mehr und dürfen den Start nicht stören.
Future<void> removeLegacyStudyPreferences() async {
  try {
    final preferences = await SharedPreferences.getInstance();
    final legacyKeys = preferences
        .getKeys()
        .where((key) => key.startsWith(kLegacyStudyVariantPrefix))
        .toList(growable: false);
    for (final key in legacyKeys) {
      await preferences.remove(key);
    }
  } catch (_) {
    // Ohne Zugriff bleiben die Werte liegen; sie werden nirgends gelesen.
  }
}
