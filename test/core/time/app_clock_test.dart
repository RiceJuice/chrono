import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Echte Zeit in den Tests: Sa 05.12.2026, 10:00 Uhr (lokal).
final _realStart = DateTime(2026, 12, 5, 10);

/// Lässt die echte Uhr in den Tests vorlaufen.
class _FakeRealClock {
  _FakeRealClock(this.now);
  DateTime now;
  void advance(Duration duration) => now = now.add(duration);
}

bool get _isBerlinLikeZone =>
    DateTime(2026, 7, 1).timeZoneOffset == const Duration(hours: 2) &&
    DateTime(2026, 12, 1).timeZoneOffset == const Duration(hours: 1);

const _berlinOnly = 'Sommerzeit-Fälle nur mit TZ=Europe/Berlin prüfbar';

void main() {
  late _FakeRealClock real;
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    real = _FakeRealClock(_realStart);
    AppClock.debugReset();
    AppClock.debugOverride(realNow: () => real.now);
    container = ProviderContainer();
  });

  tearDown(() {
    container.dispose();
    AppClock.debugReset();
  });

  AppClockController controller() => container.read(appClockProvider.notifier);

  group('ohne Studienzeit', () {
    test('liefert die echte Zeit', () {
      expect(AppClock.now(), _realStart);
      expect(AppClock.isSimulated, isFalse);
      expect(container.read(appClockProvider), Duration.zero);
      expect(AppDateTime.todayLocal(), DateTime(2026, 12, 5));
    });

    test('Umrechnungen ändern nichts', () {
      final value = DateTime(2026, 12, 5, 14, 15);
      expect(AppClock.toRealTime(value), value);
      expect(AppClock.toAppTime(value), value);
    });
  });

  group('Versatz', () {
    test(
      'Studienzeit gilt sofort und läuft mit der echten Zeit weiter',
      () async {
        await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));

        expect(AppClock.isSimulated, isTrue);
        expect(AppClock.now(), DateTime(2026, 7, 11, 12, 30));
        expect(container.read(appClockProvider), AppClock.offset);

        real.advance(const Duration(minutes: 95, seconds: 20));
        expect(AppClock.now(), DateTime(2026, 7, 11, 14, 5, 20));
        expect(
          AppClock.realNow(),
          _realStart.add(const Duration(minutes: 95, seconds: 20)),
        );
      },
    );

    test('Versatz = gewählte Zeit minus echte Zeit, in UTC', () async {
      final chosen = DateTime(2026, 7, 11, 12, 30);
      await controller().setAppTime(chosen);
      expect(AppClock.offset, chosen.toUtc().difference(_realStart.toUtc()));
      expect(AppClock.now().toUtc(), real.now.toUtc().add(AppClock.offset));
    });

    test('AppDateTime nutzt die Uhr als Standardwert', () async {
      await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));

      expect(AppDateTime.todayLocal(), DateTime(2026, 7, 11));
      expect(AppDateTime.nowLocal(), DateTime(2026, 7, 11, 12, 30));
      expect(AppDateTime.isTodayLocal(DateTime(2026, 7, 11, 8)), isTrue);
      expect(AppDateTime.isTodayLocal(DateTime(2026, 12, 5, 8)), isFalse);
      expect(AppDateTime.isPastInstant(DateTime(2026, 7, 11, 12)), isTrue);
      expect(AppDateTime.isPastInstant(DateTime(2026, 7, 11, 13)), isFalse);
      expect(AppDateTime.isBeforeTodayLocal(DateTime(2026, 7, 10)), isTrue);
    });

    test('Umrechnung in echte Zeit und zurück', () async {
      await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));

      final segmentStart = DateTime(2026, 7, 11, 13);
      final segmentEnd = DateTime(2026, 7, 11, 13, 45);
      final realStart = AppClock.toRealTime(segmentStart);
      final realEnd = AppClock.toRealTime(segmentEnd);

      // In 30 Minuten Studienzeit beginnt der Punkt, also auch in 30 Minuten
      // echter Zeit; die Dauer bleibt gleich.
      expect(realStart.difference(real.now), const Duration(minutes: 30));
      expect(realEnd.difference(realStart), const Duration(minutes: 45));
      expect(AppClock.toAppTime(realStart), segmentStart);
      expect(AppClock.toRealTime(segmentStart.toUtc()).isUtc, isTrue);
    });
  });

  group('Echte Zeit und Neustart', () {
    test('„Echte Zeit“ stellt alles zurück', () async {
      await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));
      await controller().useRealTime();

      expect(AppClock.isSimulated, isFalse);
      expect(AppClock.now(), real.now);
      expect(container.read(appClockProvider), Duration.zero);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.containsKey(kStudyTimeOffsetPreferenceKey), isFalse);
    });

    test('die Studienzeit überlebt einen Neustart', () async {
      await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));
      final offset = AppClock.offset;

      // Neustart: Uhr ohne Versatz, dann gespeicherten Wert laden.
      AppClock.debugReset();
      AppClock.debugOverride(realNow: () => real.now);
      expect(AppClock.isSimulated, isFalse);

      real.advance(const Duration(minutes: 10));
      expect(await bootstrapAppClock(), offset);
      expect(AppClock.now(), DateTime(2026, 7, 11, 12, 40));

      final restarted = ProviderContainer();
      addTearDown(restarted.dispose);
      expect(restarted.read(appClockProvider), offset);
    });

    test('ohne gespeicherten Wert startet die echte Zeit', () async {
      expect(await bootstrapAppClock(), Duration.zero);
      expect(AppClock.now(), _realStart);
    });

    test('ein kaputter gespeicherter Wert löst keinen Fehler aus', () async {
      SharedPreferences.setMockInitialValues({
        kStudyTimeOffsetPreferenceKey: 'kaputt',
      });
      expect(await bootstrapAppClock(), Duration.zero);
      expect(AppClock.isSimulated, isFalse);
    });
  });

  group('Kalender', () {
    test('neue Studienzeit wählt den neuen Tag als heute', () async {
      final selected = container.listen(selectedDayProvider, (_, _) {});
      final focused = container.listen(focusedDayProvider, (_, _) {});
      addTearDown(selected.close);
      addTearDown(focused.close);
      expect(selected.read(), DateTime(2026, 12, 5));

      await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));
      expect(selected.read(), DateTime(2026, 7, 11));
      expect(focused.read(), DateTime(2026, 7, 11));

      await controller().useRealTime();
      expect(selected.read(), DateTime(2026, 12, 5));
      expect(focused.read(), DateTime(2026, 12, 5));
    });

    test(
      'mit gespeicherter Studienzeit startet der Kalender am Studientag',
      () async {
        await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));
        final restarted = ProviderContainer();
        addTearDown(restarted.dispose);
        expect(restarted.read(selectedDayProvider), DateTime(2026, 7, 11));
        expect(restarted.read(focusedDayProvider), DateTime(2026, 7, 11));
      },
    );
  });

  group('Sommerzeit', () {
    test('die Anzeige folgt der Zeitzone des simulierten Datums', () async {
      await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));
      expect(
        AppClock.now().timeZoneOffset,
        DateTime(2026, 7, 11, 12, 30).timeZoneOffset,
      );
      expect(AppClock.now().hour, 12);
    });

    test('Juli zeigt MESZ, Dezember MEZ', () async {
      await controller().setAppTime(DateTime(2026, 7, 11, 12, 30));
      expect(AppClock.now().timeZoneOffset, const Duration(hours: 2));
      expect(AppClock.now().hour, 12);
      // Der Versatz ist eine echte Dauer: 12:30 MESZ ist 10:30 UTC.
      expect(AppClock.now().toUtc().hour, 10);

      await controller().setAppTime(DateTime(2026, 12, 24, 18));
      expect(AppClock.now().timeZoneOffset, const Duration(hours: 1));
      expect(AppClock.now().hour, 18);
    }, skip: _isBerlinLikeZone ? false : _berlinOnly);

    test('Umstellung auf Sommerzeit: eine echte Stunde springt von 1:30 auf '
        '3:30', () async {
      await controller().setAppTime(DateTime(2026, 3, 29, 1, 30));
      real.advance(const Duration(hours: 1));
      expect(AppClock.now(), DateTime(2026, 3, 29, 3, 30));
      expect(AppClock.now().timeZoneOffset, const Duration(hours: 2));
    }, skip: _isBerlinLikeZone ? false : _berlinOnly);

    test('Umstellung auf Winterzeit: die Stunde von 2:00 bis 3:00 kommt '
        'zweimal', () async {
      // 2:30 MESZ am 25.10.2026, eine echte Stunde später 2:30 MEZ.
      final summer = DateTime.utc(2026, 10, 25, 0, 30).toLocal();
      expect(summer.hour, 2);
      await controller().setAppTime(summer);
      real.advance(const Duration(hours: 1));
      final winter = AppClock.now();
      expect(winter.hour, 2);
      expect(winter.minute, 30);
      expect(winter.timeZoneOffset, const Duration(hours: 1));
    }, skip: _isBerlinLikeZone ? false : _berlinOnly);

    test(
      'echte Zeit im Sommer, Studienzeit im Winter',
      () async {
        real.now = DateTime(2026, 7, 1, 9);
        await controller().setAppTime(DateTime(2026, 12, 14, 8, 15));
        expect(AppClock.now(), DateTime(2026, 12, 14, 8, 15));
        expect(AppClock.now().timeZoneOffset, const Duration(hours: 1));
        real.advance(const Duration(hours: 2));
        expect(AppClock.now(), DateTime(2026, 12, 14, 10, 15));
      },
      skip: _isBerlinLikeZone ? false : _berlinOnly,
    );
  });
}
