import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Zentrale Uhr der App (Studienversion R00b).
///
/// Die ganze App fragt hier, wie spät es ist. In der Studienversion lässt sich
/// die Uhr auf ein beliebiges Datum mit Uhrzeit stellen:
///
/// `Studienzeit = echte Zeit + Versatz`
///
/// Die Uhr läuft also weiter. Der Versatz ist der Abstand zwischen zwei
/// Zeitpunkten und wird in UTC gerechnet; die Anzeige folgt dann der
/// Zeitzone des simulierten Datums (Juli MESZ, Dezember MEZ). Ohne Versatz
/// liefert die Uhr die echte Zeit, und alles verhält sich wie bisher.
///
/// Fachstellen lesen [now] (oder die Standardwerte von `AppDateTime`).
/// Echtzeit-Stellen wie Animationen, Ablaufzeiten oder Zeitstempel beim
/// Schreiben bleiben bei `DateTime.now()`; die erlaubten Stellen stehen in
/// `docs/study/uhr-inventar.md`.
abstract final class AppClock {
  static Duration _offset = Duration.zero;
  static DateTime Function() _realNow = _systemNow;

  // Die einzige Stelle, an der die Uhr die echte Zeit liest.
  static DateTime _systemNow() => DateTime.now();

  /// Aktuelle App-Zeit in lokaler Zeit; mit Versatz die Studienzeit.
  static DateTime now() {
    final real = _realNow();
    if (_offset == Duration.zero) return real;
    return real.toUtc().add(_offset).toLocal();
  }

  /// Echte Zeit, unabhängig von einer Studienzeit.
  static DateTime realNow() => _realNow();

  /// Abstand der App-Zeit zur echten Zeit.
  static Duration get offset => _offset;

  /// `true`, solange eine Studienzeit gesetzt ist.
  static bool get isSimulated => _offset != Duration.zero;

  /// Rechnet einen Zeitpunkt der App-Zeit in echte Zeit um.
  ///
  /// Für alles, was das Betriebssystem nach der echten Uhr auswertet
  /// (ActivityKit, lokale Benachrichtigungen). Dauern bleiben gleich lang.
  static DateTime toRealTime(DateTime appTime) {
    if (_offset == Duration.zero) return appTime;
    final real = appTime.toUtc().subtract(_offset);
    return appTime.isUtc ? real : real.toLocal();
  }

  /// Rechnet einen echten Zeitpunkt in App-Zeit um (Gegenstück zu
  /// [toRealTime]).
  static DateTime toAppTime(DateTime realTime) {
    if (_offset == Duration.zero) return realTime;
    final app = realTime.toUtc().add(_offset);
    return realTime.isUtc ? app : app.toLocal();
  }

  /// Versatz, bei dem jetzt gerade [appTime] gilt.
  static Duration offsetFor(DateTime appTime) {
    return appTime.toUtc().difference(_realNow().toUtc());
  }

  static void _apply(Duration offset) => _offset = offset;

  /// Nur für Tests: echte Zeit und Versatz festlegen.
  @visibleForTesting
  static void debugOverride({DateTime Function()? realNow, Duration? offset}) {
    if (realNow != null) _realNow = realNow;
    if (offset != null) _offset = offset;
  }

  /// Nur für Tests: zurück zur Systemuhr ohne Versatz.
  @visibleForTesting
  static void debugReset() {
    _realNow = _systemNow;
    _offset = Duration.zero;
  }
}

/// Gespeicherter Versatz in Millisekunden (SharedPreferences).
const String kStudyTimeOffsetPreferenceKey = 'study_time_offset_ms';

/// Lädt einen gespeicherten Versatz vor dem ersten Frame, damit die App
/// direkt mit der Studienzeit startet (z. B. mit dem simulierten Tag als
/// heute).
Future<Duration> bootstrapAppClock() async {
  try {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getInt(kStudyTimeOffsetPreferenceKey);
    AppClock._apply(
      stored == null ? Duration.zero : Duration(milliseconds: stored),
    );
  } catch (_) {
    // Ohne gespeicherten Wert gilt die echte Zeit.
    AppClock._apply(Duration.zero);
  }
  return AppClock.offset;
}

/// Versatz der Studienzeit. Was davon abhängt, was „heute“ oder „jetzt“ ist,
/// beobachtet diesen Provider und baut bei einer Änderung neu auf.
final appClockProvider = NotifierProvider<AppClockController, Duration>(
  AppClockController.new,
);

class AppClockController extends Notifier<Duration> {
  @override
  Duration build() => AppClock.offset;

  /// Stellt die App-Zeit auf [appTime]. Wirkt sofort und bleibt nach einem
  /// Neustart erhalten.
  Future<void> setAppTime(DateTime appTime) {
    return _set(AppClock.offsetFor(appTime));
  }

  /// Zurück zur echten Zeit.
  Future<void> useRealTime() => _set(Duration.zero);

  Future<void> _set(Duration value) async {
    // Auf Millisekunden wie im Speicher, damit nach einem Neustart genau
    // dieselbe Zeit gilt.
    final offset = Duration(milliseconds: value.inMilliseconds);
    AppClock._apply(offset);
    state = offset;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (offset == Duration.zero) {
        await preferences.remove(kStudyTimeOffsetPreferenceKey);
      } else {
        await preferences.setInt(
          kStudyTimeOffsetPreferenceKey,
          offset.inMilliseconds,
        );
      }
    } catch (_) {
      // Ohne Speicher gilt die Zeit bis zum nächsten Neustart.
    }
  }
}
