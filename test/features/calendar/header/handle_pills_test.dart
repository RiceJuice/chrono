import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_handle_pills.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_navigation.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

class _Harness extends StatefulWidget {
  const _Harness({
    required this.initialDay,
    required this.onNavigate,
    this.onVerticalDrag,
    this.weekFormat = false,
  });

  final DateTime initialDay;
  final ValueChanged<int> onNavigate;
  final VoidCallback? onVerticalDrag;
  final bool weekFormat;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late DateTime focused = widget.initialDay;

  @override
  Widget build(BuildContext context) {
    // Wie im Kalenderkopf: vertikales Ziehen liegt auf der ganzen Fläche.
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: (_) => widget.onVerticalDrag?.call(),
      child: CalendarHandlePills(
        focusedDay: focused,
        weekFormat: widget.weekFormat,
        isHandlePressed: false,
        onNavigate: (offset) {
          widget.onNavigate(offset);
          setState(() {
            focused = calendarPageStart(
              focused,
              weekFormat: widget.weekFormat,
              offset: offset,
            );
          });
        },
      ),
    );
  }
}

Future<void> _pump(WidgetTester tester, Widget child, {double width = 320}) {
  tester.view.physicalSize = Size(width, 200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

Offset _slot(WidgetTester tester, int slot) {
  final row = tester.getRect(find.byType(CalendarHandlePills));
  return Offset(
    row.center.dx + CalendarHandlePills.slotCenter(slot.toDouble()),
    row.center.dy,
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  test('Slots: 4 x 44 + 56 = 232 dp, ohne Überlappung', () {
    expect(CalendarHandlePills.totalWidth, 232);
    expect(CalendarHandlePills.slotCenter(1), 50);
    expect(CalendarHandlePills.slotCenter(2), 94);
    expect(CalendarHandlePills.slotCenter(-2), -94);
    // Rand des äußeren Slots = halbe Gesamtbreite.
    expect(CalendarHandlePills.slotCenter(2) + 22, 116);
  });

  test('Strichbreite und Deckkraft', () {
    expect(CalendarHandlePills.strokeWidthFor(1), 24);
    expect(CalendarHandlePills.strokeWidthFor(-2), 14);
    expect(CalendarHandlePills.strokeWidthFor(3), 0);
    expect(CalendarHandlePills.strokeOpacityFor(2, isDark: false), 0.2);
  });

  for (final entry in {
    'hell': () => AppTheme.light,
    'dunkel': () => AppTheme.dark,
  }.entries) {
    testWidgets('Strich ±1 hat mindestens 3:1 Kontrast (${entry.key})', (
      tester,
    ) async {
      final scheme = entry.value().colorScheme;
      final stroke = Color.alphaBlend(
        scheme.onSurface.withValues(
          alpha: CalendarHandlePills.strokeOpacityFor(
            1,
            isDark: scheme.brightness == Brightness.dark,
          ),
        ),
        scheme.surfaceContainer,
      );
      expect(
        _contrast(stroke, scheme.surfaceContainer),
        greaterThanOrEqualTo(3),
      );
    });
  }

  group('Ziel wie beim Wischen', () {
    test('Monat: der 1., im Monat von heute: heute', () {
      expect(
        calendarSwipeTargetDay(
          focusedDay: DateTime(2026, 11, 29),
          selectedDay: DateTime(2026, 11, 29),
          weekFormat: false,
          offset: 2,
          today: DateTime(2026, 11, 29),
        ),
        DateTime(2027, 1, 1),
      );
      expect(
        calendarSwipeTargetDay(
          focusedDay: DateTime(2026, 9, 1),
          selectedDay: DateTime(2026, 9, 1),
          weekFormat: false,
          offset: 2,
          today: DateTime(2026, 11, 29),
        ),
        DateTime(2026, 11, 29),
      );
    });

    test('Woche: gleicher Wochentag', () {
      expect(
        calendarSwipeTargetDay(
          focusedDay: DateTime(2026, 11, 25),
          selectedDay: DateTime(2026, 11, 25), // Mittwoch
          weekFormat: true,
          offset: -1,
        ),
        DateTime(2026, 11, 18),
      );
    });
  });

  testWidgets('Tippen auf ±1 und ±2 springt in den richtigen Monat', (
    tester,
  ) async {
    final calls = <int>[];
    await _pump(
      tester,
      _Harness(initialDay: DateTime(2026, 11, 29), onNavigate: calls.add),
    );
    expect(find.bySemanticsLabel('Zum Dezember wechseln'), findsOneWidget);
    expect(find.bySemanticsLabel('Zum Januar wechseln'), findsOneWidget);
    expect(find.bySemanticsLabel('Zum Oktober wechseln'), findsOneWidget);
    expect(find.bySemanticsLabel('Zum September wechseln'), findsOneWidget);

    await tester.tapAt(_slot(tester, 1));
    await tester.pumpAndSettle();
    await tester.tapAt(_slot(tester, -2));
    await tester.pumpAndSettle();
    // Griff löst keine Navigation aus.
    await tester.tapAt(_slot(tester, 0));
    await tester.pumpAndSettle();
    expect(calls, [1, -2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wischen auf der Reihe wechselt um einen Monat', (tester) async {
    final calls = <int>[];
    await _pump(
      tester,
      _Harness(initialDay: DateTime(2026, 11, 29), onNavigate: calls.add),
    );
    await tester.flingFrom(_slot(tester, 1), const Offset(-80, 0), 800);
    await tester.pumpAndSettle();
    await tester.flingFrom(_slot(tester, 0), const Offset(80, 0), 800);
    await tester.pumpAndSettle();
    expect(calls, [1, -1]);
  });

  testWidgets('Vertikales Ziehen nur am Griff', (tester) async {
    var verticalDrags = 0;
    await _pump(
      tester,
      _Harness(
        initialDay: DateTime(2026, 11, 29),
        onNavigate: (_) {},
        onVerticalDrag: () => verticalDrags++,
      ),
    );
    await tester.dragFrom(_slot(tester, 1), const Offset(0, 60));
    await tester.dragFrom(_slot(tester, -2), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(verticalDrags, 0);
    await tester.dragFrom(_slot(tester, 0), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(verticalDrags, greaterThan(0));
  });

  testWidgets('Wochenformat: Striche stehen für Wochen', (tester) async {
    await _pump(
      tester,
      _Harness(
        initialDay: DateTime(2026, 11, 25),
        onNavigate: (_) {},
        weekFormat: true,
      ),
    );
    expect(find.bySemanticsLabel('Zur Woche 49 wechseln'), findsOneWidget);
    expect(find.bySemanticsLabel('Zur Woche 47 wechseln'), findsOneWidget);
  });

  testWidgets('Am Rand des Kalenderbereichs entfallen die Striche', (
    tester,
  ) async {
    await _pump(
      tester,
      _Harness(initialDay: kCalendarTableFirstDay, onNavigate: (_) {}),
    );
    expect(find.bySemanticsLabel(RegExp('Dezember')), findsNothing);
    expect(find.bySemanticsLabel('Zum Februar wechseln'), findsOneWidget);
  });

  testWidgets('Reihe passt bei 320 dp ohne Überlauf, Animation läuft durch', (
    tester,
  ) async {
    await _pump(
      tester,
      _Harness(initialDay: DateTime(2026, 11, 29), onNavigate: (_) {}),
    );
    expect(tester.getSize(find.byType(CalendarHandlePills)).width, 320);
    await tester.tapAt(_slot(tester, 1));
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Zum Februar wechseln'), findsOneWidget);
  });
}
