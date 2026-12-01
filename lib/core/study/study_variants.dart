import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Studienmodus: umschaltbare Varianten für die Nutzerstudie „Chrono neu“.
///
/// Alle Variantenabfragen laufen über [studyVariantProvider], damit sich der
/// Studiencode später an einer Stelle wieder entfernen lässt.
enum StudyFeature {
  /// R01a: Zu einem Monat oder Datum springen.
  nav(
    label: 'Monatsnavigation',
    variants: [
      StudyVariantOption(StudyNavVariant.current, 'Bisher'),
      StudyVariantOption(StudyNavVariant.monthTitle, 'A: Monatsname als Menü'),
      StudyVariantOption(
        StudyNavVariant.handlePills,
        'C: Striche neben dem Griff',
      ),
      StudyVariantOption(
        StudyNavVariant.handleLabels,
        'D – Nachbarmonate am Griff',
      ),
      StudyVariantOption(
        StudyNavVariant.monthTitleHandleLabels,
        'A + D – Monatsmenü und Nachbarmonate',
      ),
    ],
  );

  const StudyFeature({required this.label, required this.variants});

  final String label;

  /// Erlaubte Werte; der erste ist der Standard („bisher“).
  final List<StudyVariantOption> variants;

  String get defaultValue => variants.first.value;

  bool allows(String value) => variants.any((v) => v.value == value);

  String get _preferenceKey => 'study_variant_$name';
}

class StudyVariantOption {
  const StudyVariantOption(this.value, this.label);

  final String value;
  final String label;
}

/// Werte des Features [StudyFeature.nav].
abstract final class StudyNavVariant {
  static const current = 'current';
  static const monthTitle = 'month_title';
  static const handlePills = 'handle_pills';
  static const handleLabels = 'handle_labels';

  /// Kombination: Titel wie A, Griffzeile wie D.
  static const monthTitleHandleLabels = 'month_title_handle_labels';

  /// Titel mit Monatsmenü (A)? Gilt für A allein und in Kombinationen.
  static bool hasMonthTitleMenu(String value) =>
      value == monthTitle || value == monthTitleHandleLabels;

  /// Striche neben dem Griff (C)?
  static bool hasHandlePills(String value) => value == handlePills;

  /// Nachbarmonate neben dem Griff (D)? Gilt für D allein und in Kombinationen.
  static bool hasHandleLabels(String value) =>
      value == handleLabels || value == monthTitleHandleLabels;
}

class StudyVariantsController extends Notifier<Map<StudyFeature, String>> {
  bool _hasLocalChange = false;

  @override
  Map<StudyFeature, String> build() {
    unawaited(_load());
    return _defaults();
  }

  static Map<StudyFeature, String> _defaults() => {
    for (final feature in StudyFeature.values) feature: feature.defaultValue,
  };

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (_hasLocalChange) return;
      final loaded = _defaults();
      for (final feature in StudyFeature.values) {
        final stored = preferences.getString(feature._preferenceKey);
        if (stored != null && feature.allows(stored)) {
          loaded[feature] = stored;
        }
      }
      state = loaded;
    } catch (_) {
      // Ohne gespeicherte Auswahl gelten die Standardwerte.
    }
  }

  Future<void> set(StudyFeature feature, String value) async {
    if (!feature.allows(value)) return;
    _hasLocalChange = true;
    state = {...state, feature: value};
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(feature._preferenceKey, value);
    } catch (_) {
      // Auswahl gilt dann nur im Speicher.
    }
  }

  Future<void> resetAll() async {
    for (final feature in StudyFeature.values) {
      await set(feature, feature.defaultValue);
    }
  }
}

final studyVariantsProvider =
    NotifierProvider<StudyVariantsController, Map<StudyFeature, String>>(
      StudyVariantsController.new,
    );

/// Einziger Zugriff auf die gewählte Variante eines Features.
final studyVariantProvider = Provider.family<String, StudyFeature>((
  ref,
  feature,
) {
  return ref.watch(studyVariantsProvider)[feature] ?? feature.defaultValue;
});
