import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kMealPagerNudgeDoneKey = 'meal_pager_nudge_done';

/// Ob das Speiseplan-Modal beim Öffnen kurz anwischt, um das Wischen zu
/// zeigen. `true`, bis der Nutzer zum ersten Mal selbst gewischt oder die
/// Pille benutzt hat; gespeichert auf dem Gerät.
final mealPagerNudgePendingProvider =
    AsyncNotifierProvider<MealPagerNudgeNotifier, bool>(
      MealPagerNudgeNotifier.new,
    );

class MealPagerNudgeNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return !(prefs.getBool(_kMealPagerNudgeDoneKey) ?? false);
    } catch (_) {
      // Ohne Speicher lieber nicht anstupsen.
      return false;
    }
  }

  /// Erste eigene Interaktion: ab jetzt kein Anstupser mehr.
  Future<void> markDone() async {
    if (state.asData?.value == false) return;
    state = const AsyncData(false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kMealPagerNudgeDoneKey, true);
    } catch (_) {
      // Nur Komfort; ein erneuter Anstupser ist harmlos.
    }
  }
}
