// Golden-Tests der Tagesmarkierungen (R10): Punkte statt Pillen, mehrtägige
// Termine verkettet. Die Bilder liegen unter `goldens/` und werden mit
// `flutter test --update-goldens test/features/calendar/header/calendar_day_markers_golden_test.dart`
// neu erzeugt.
//
// Die Bilder entstehen unter Linux mit echter Schrift (Roboto aus dem
// Flutter-SDK). Andere Betriebssysteme rendern Schrift minimal anders; dort
// werden die Vergleiche übersprungen (z. B. Xcode Cloud auf macOS).

import 'dart:async';
import 'dart:io';

import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filter_text.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/custom_table_calendar.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/week_timetable_mobile_day_header.dart';
import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

import 'study_account_marker_fixture.dart';

final bool _skipGoldens = !Platform.isLinux;

late ThemeData _lightTheme;
late ThemeData _darkTheme;

const double _width = 393;
const double _scale = 3;

Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final name in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]) {
    final file = File('$dir/$name');
    if (!file.existsSync()) continue;
    loader.addFont(
      file.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  }
  await loader.load();
}

class _FixedFilters extends CalendarFiltersNotifier {
  _FixedFilters(this.choirs);

  final List<String> choirs;

  @override
  CalendarFiltersState build() {
    final normalized = normalizedCalendarFilterList(choirs);
    return CalendarFiltersState(
      choirs: normalized,
      defaultChoirs: normalized,
      hasInitializedDefaults: true,
    );
  }
}

/// Stellt die Studienzeit über [AppClock] ein (echte Zeit bleibt der
/// 09.12.2026, der Versatz führt zum Studientag).
void _setStudyTime(DateTime studyTime) {
  AppClock.debugOverride(realNow: () => DateTime(2026, 12, 9, 10));
  AppClock.debugOverride(offset: AppClock.offsetFor(studyTime));
}

Future<void> _pump(
  WidgetTester tester, {
  required String caption,
  required List<CalendarEntry> entries,
  required Widget calendar,
  required bool dark,
  List<String> choirs = const ['Giehl'],
  Set<DateTime> holidays = const {},
  Set<DateTime> breakDays = const {},
  double textScale = 1,
  double height = 300,
}) async {
  // Goldens werden in logischen Pixeln aufgenommen. Damit Punkte und Linien
  // im Bild prüfbar sind, wird der Kalender dreifach vergrößert gezeichnet.
  tester.view.physicalSize = Size(_width * _scale, height * _scale);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        calendarEntriesInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(entries),
        ),
        calendarBreakDaysInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(breakDays),
        ),
        calendarHolidayDaysInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(holidays),
        ),
        calendarFiltersProvider.overrideWith(() => _FixedFilters(choirs)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _lightTheme,
        darkTheme: _darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        // Handy-Hochformat wie iPhone 15, unabhängig von der Bildgröße.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(_width, height),
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: const ValueKey('golden'),
              child: SizedBox(
                width: _width * _scale,
                child: FittedBox(
                  alignment: Alignment.topLeft,
                  fit: BoxFit.fitWidth,
                  child: SizedBox(
                    width: _width,
                    child: Material(
                      child: ColoredBox(
                        // Hintergrund wie im Kalenderkopf ([CalendarHeader]).
                        color: Theme.of(context).colorScheme.surfaceContainer,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                              child: Text(
                                caption,
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ),
                            SizedBox(width: _width, child: calendar),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // Streams liefern, Einblendung der Auswahl abschließen.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
}

Widget _month() => CustomTableCalendar(
  calendarFormat: CalendarFormat.month,
  onFormatChanged: (_) {},
);

Future<void> _expectGolden(WidgetTester tester, String name) async {
  await expectLater(
    find.byKey(const ValueKey('golden')),
    matchesGoldenFile('goldens/$name.png'),
  );
}

DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

CalendarEntry _entry(
  String id,
  String name,
  CalendarEntryType type,
  DateTime start,
  DateTime end, {
  BackendChoir choir = BackendChoir.giehl,
  bool isTrip = false,
}) => CalendarEntry(
  id: id,
  eventName: name,
  startTime: start,
  endTime: end,
  accentColor: Colors.blue,
  type: type,
  choirs: [choir],
  isTrip: isTrip,
);

/// Synthetisch: Reise Fr 17. bis Mo 20.07. über den Zeilenumbruch, Reise am
/// Monatsrand (30.07. bis 02.08.), ein Tag mit drei Terminen (08.07.) und ein
/// einzelner Termin (24.07.).
final List<CalendarEntry> _syntheticJuly = [
  _entry(
    'reise',
    'Konzertreise',
    CalendarEntryType.event,
    _l(2026, 7, 17, 8),
    _l(2026, 7, 20, 19),
    isTrip: true,
  ),
  _entry(
    'rand',
    'Chorfreizeit',
    CalendarEntryType.choir,
    _l(2026, 7, 30, 9),
    _l(2026, 8, 2, 16),
  ),
  _entry(
    'a',
    'Probe',
    CalendarEntryType.choir,
    _l(2026, 7, 8, 9),
    _l(2026, 7, 8, 10),
    choir: BackendChoir.dkm,
  ),
  _entry(
    'b',
    'Konzert',
    CalendarEntryType.event,
    _l(2026, 7, 8, 12),
    _l(2026, 7, 8, 13),
  ),
  _entry(
    'c',
    'Messe',
    CalendarEntryType.event,
    _l(2026, 7, 8, 18),
    _l(2026, 7, 8, 19),
    choir: BackendChoir.raedlinger,
  ),
  _entry(
    'd',
    'Vesper',
    CalendarEntryType.event,
    _l(2026, 7, 24, 15),
    _l(2026, 7, 24, 16),
  ),
];

const _syntheticChoirs = ['Giehl', 'DKM', 'Rädlinger'];

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    // Die Überschriften-Schrift des Themes (Google Fonts) liegt nicht als
    // Asset vor; der Kalender nutzt sie nicht. Fehlgeschlagenes Laden hier
    // abfangen, damit es keinen Test stört.
    await runZonedGuarded(() async {
      _lightTheme = AppTheme.light;
      _darkTheme = AppTheme.dark;
      try {
        await GoogleFonts.pendingFonts();
      } catch (_) {}
    }, (_, _) {});
    await initializeDateFormatting('de');
    await _loadRealFonts();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(AppClock.debugReset);

  for (final dark in [false, true]) {
    final mode = dark ? 'dunkel' : 'hell';

    testWidgets('A2/F3 Juni 2026 mit Testkonto ($mode)', (tester) async {
      // A1: Studientag 22.06.2026, Montag.
      _setStudyTime(DateTime(2026, 6, 22, 10));
      await _pump(
        tester,
        caption: 'R10 · A1/A2/F3 · Juni 2026 · Testkonto · $mode',
        entries: studyAccountEntries,
        holidays: studyAccountHolidays,
        breakDays: studyAccountBreakDays,
        calendar: _month(),
        dark: dark,
      );
      await _expectGolden(tester, 'r10_juni_2026_testkonto_$mode');
    }, skip: _skipGoldens);

    testWidgets('A4 Juli 2026 mit Testkonto ($mode)', (tester) async {
      _setStudyTime(DateTime(2026, 7, 1, 10));
      await _pump(
        tester,
        caption: 'R10 · A4 · Juli 2026 · Testkonto · $mode',
        entries: studyAccountEntries,
        holidays: studyAccountHolidays,
        breakDays: studyAccountBreakDays,
        calendar: _month(),
        dark: dark,
      );
      await _expectGolden(tester, 'r10_juli_2026_testkonto_$mode');
    }, skip: _skipGoldens);

    testWidgets('A5 Mai 2026 mit Testkonto ($mode)', (tester) async {
      _setStudyTime(DateTime(2026, 5, 18, 10));
      await _pump(
        tester,
        caption: 'R10 · A5 · Mai 2026 · Testkonto · $mode',
        entries: studyAccountEntries,
        holidays: studyAccountHolidays,
        breakDays: studyAccountBreakDays,
        calendar: _month(),
        dark: dark,
      );
      expect(tester.takeException(), isNull);
      await _expectGolden(tester, 'r10_mai_2026_testkonto_$mode');
    }, skip: _skipGoldens);

    testWidgets('synthetisch Juli 2026, Auswahl auf Reisetag ($mode)', (
      tester,
    ) async {
      _setStudyTime(DateTime(2026, 7, 18, 10));
      await _pump(
        tester,
        caption:
            'R10 · synthetisch · Reise 17.–20.07., Rand, 3 Termine · $mode',
        entries: _syntheticJuly,
        choirs: _syntheticChoirs,
        calendar: _month(),
        dark: dark,
      );
      await _expectGolden(tester, 'r10_synthetisch_juli_$mode');
    }, skip: _skipGoldens);

    testWidgets('synthetisch Wochenkopf ($mode)', (tester) async {
      _setStudyTime(DateTime(2026, 7, 15, 10));
      await _pump(
        tester,
        caption: 'R10 · Wochenkopf 13.–19.07. · Reise ab Fr · $mode',
        entries: _syntheticJuly,
        choirs: _syntheticChoirs,
        calendar: const WeekTimetableMobileDayHeader(
          showSelectedDayIndicator: true,
        ),
        dark: dark,
        height: 110,
      );
      await _expectGolden(tester, 'r10_wochenkopf_$mode');
    }, skip: _skipGoldens);
  }

  testWidgets('synthetisch Juli 2026, große Schrift (dunkel)', (tester) async {
    _setStudyTime(DateTime(2026, 7, 18, 10));
    await _pump(
      tester,
      caption: 'R10 · große Schrift 200 %',
      entries: _syntheticJuly,
      choirs: _syntheticChoirs,
      calendar: _month(),
      dark: true,
      textScale: 2,
      height: 330,
    );
    expect(tester.takeException(), isNull);
    await _expectGolden(tester, 'r10_synthetisch_juli_grosse_schrift_dunkel');
  }, skip: _skipGoldens);

  testWidgets('Semantik nennt den mehrtägigen Termin', (tester) async {
    final handle = tester.ensureSemantics();
    _setStudyTime(DateTime(2026, 7, 1, 10));
    await _pump(
      tester,
      caption: 'Semantik',
      entries: studyAccountEntries,
      calendar: _month(),
      dark: false,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Samstag, 11\. Juli 2026\nKonzertreise Kaufungen .*, Tag 1 von 2$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Sonntag, 12\. Juli 2026\nKonzertreise Kaufungen .*, Tag 2 von 2$',
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('Semantik im Wochenkopf', (tester) async {
    final handle = tester.ensureSemantics();
    _setStudyTime(DateTime(2026, 7, 15, 10));
    await _pump(
      tester,
      caption: 'Semantik',
      entries: _syntheticJuly,
      calendar: const WeekTimetableMobileDayHeader(
        showSelectedDayIndicator: true,
      ),
      dark: false,
      height: 110,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'Konzertreise, Tag 2 von 4')),
      findsOneWidget,
    );
    handle.dispose();
  });
}
