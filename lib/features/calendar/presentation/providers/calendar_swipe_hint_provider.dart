import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kCalendarSwipeHintDoneKey = 'calendar_swipe_hint_done';

/// Ob die Kalenderleiste oben einmal kurz nach rechts und links wackeln soll,
/// um das horizontale Wischen zu zeigen (Studienversion).
///
/// `true`, bis der Hinweis einmal gestartet ist oder der Nutzer selbst
/// gewischt hat; gespeichert auf dem Gerät. Die Testleitung setzt ihn im
/// Menü „Studienmodus“ für die nächste Person zurück.
final calendarSwipeHintPendingProvider =
    AsyncNotifierProvider<CalendarSwipeHintNotifier, bool>(
      CalendarSwipeHintNotifier.new,
    );

class CalendarSwipeHintNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return !(prefs.getBool(kCalendarSwipeHintDoneKey) ?? false);
    } catch (_) {
      // Ohne Speicher lieber nicht wackeln.
      return false;
    }
  }

  /// Hinweis gezeigt oder selbst gewischt: ab jetzt kein Wackeln mehr.
  Future<void> markDone() async {
    if (state.asData?.value == false) return;
    state = const AsyncData(false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kCalendarSwipeHintDoneKey, true);
    } catch (_) {
      // Nur Komfort; ein erneutes Wackeln ist harmlos.
    }
  }

  /// Für die nächste Person: Der Hinweis erscheint wieder, sobald der
  /// Kalender sichtbar ist.
  Future<void> reset() async {
    state = const AsyncData(true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(kCalendarSwipeHintDoneKey);
    } catch (_) {
      // Ohne Speicher gilt der Hinweis bis zum nächsten App-Start.
    }
  }
}
