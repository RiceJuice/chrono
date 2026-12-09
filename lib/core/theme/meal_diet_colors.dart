import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:flutter/material.dart';

/// Farben einer Speiseplan-Kennzeichnung (Foto-Badge und Schiebepille).
///
/// Die Kennzeichnung steht nie nur über die Farbe: Badge und Pille zeigen
/// immer auch ein Symbol, das Badge zusätzlich den Text.
@immutable
class MealDietColors {
  const MealDietColors({
    required this.light,
    required this.medium,
    required this.onLight,
  });

  /// Helle Fläche (Badge-Hintergrund, Thumb der Pille).
  final Color light;

  /// Mittlere Farbe (Rand von Badge und Thumb).
  final Color medium;

  /// Schrift und Symbol auf [light]; Kontrast über 7:1.
  final Color onLight;

  static const vegetarian = MealDietColors(
    light: Color(0xFFD9EFCB),
    medium: Color(0xFF6BAF4B),
    onLight: Color(0xFF24501A),
  );

  static const vegan = MealDietColors(
    light: Color(0xFFCDEFE2),
    medium: Color(0xFF3FA37F),
    onLight: Color(0xFF114E3A),
  );

  static const meat = MealDietColors(
    light: Color(0xFFF7D9CF),
    medium: Color(0xFFC9654A),
    onLight: Color(0xFF6A2314),
  );

  static const fish = MealDietColors(
    light: Color(0xFFD2E4F6),
    medium: Color(0xFF4C89C4),
    onLight: Color(0xFF163C63),
  );

  /// Ohne genaue Kennzeichnung („Keine Einschränkung“): Chrono-Beige.
  static const neutral = MealDietColors(
    light: Color(0xFFEDE5D6),
    medium: Color(0xFFCBBBA0),
    onLight: Color(0xFF4A3F2C),
  );

  /// Gleiche Farben im hellen und dunklen Modus: die helle Fläche mit dunkler
  /// Schrift ist auf Foto, hellem und dunklem Sheet gut lesbar.
  static MealDietColors of(MealDietKind kind) => switch (kind) {
    MealDietKind.vegetarian => vegetarian,
    MealDietKind.vegan => vegan,
    MealDietKind.meat => meat,
    MealDietKind.fish => fish,
    MealDietKind.unknown => neutral,
  };
}
