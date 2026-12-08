import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_handle.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_handle_labels.dart';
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

Widget _fade(Widget child) =>
    AnimatedSwitcher(duration: const Duration(milliseconds: 420), child: child);

class _Harness extends StatefulWidget {
  const _Harness({
    required this.initialDay,
    this.onNavigate,
    this.onVerticalDrag,
    this.onHandleTap,
    this.weekFormat = false,
  });

  final DateTime initialDay;
  final ValueChanged<int>? onNavigate;
  final VoidCallback? onVerticalDrag;
  final VoidCallback? onHandleTap;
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
      child: CalendarHandleLabels(
        focusedDay: focused,
        weekFormat: widget.weekFormat,
        isHandlePressed: false,
        transitionBuilder: _fade,
        onHandleTapDown: (_) => widget.onHandleTap?.call(),
        onNavigate: (offset) {
          widget.onNavigate?.call(offset);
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

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 320,
  double textScale = 1,
  ThemeData? theme,
}) {
  tester.view.physicalSize = Size(width, 200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 200),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          // Wie im Kalenderkopf: Höhe ergibt sich aus dem Inhalt.
          body: Column(mainAxisSize: MainAxisSize.min, children: [child]),
        ),
      ),
    ),
  );
}

Rect _labelRect(WidgetTester tester, String semanticLabel) =>
    tester.getRect(find.bySemanticsLabel(semanticLabel));

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  for (final entry in {
    'hell': () => AppTheme.light,
    'dunkel': () => AppTheme.dark,
  }.entries) {
    testWidgets('Beschriftung hat mindestens 3:1 Kontrast (${entry.key})', (
      tester,
    ) async {
      final scheme = entry.value().colorScheme;
      final label = Color.alphaBlend(
        CalendarHandleLabels.labelColor(scheme),
        scheme.surfaceContainer,
      );
      expect(
        _contrast(label, scheme.surfaceContainer),
        greaterThanOrEqualTo(3),
      );
    });
  }

  testWidgets('Zeile ist 36 dp hoch, auch bei großer Schrift', (tester) async {
    await _pump(tester, _Harness(initialDay: DateTime(2026, 12, 1)));
    expect(
      tester.getSize(find.byType(CalendarHandleLabels)).height,
      CalendarHandleLabels.rowHeight,
    );
    await _pump(
      tester,
      _Harness(initialDay: DateTime(2026, 12, 1)),
      textScale: 3,
    );
    expect(tester.getSize(find.byType(CalendarHandleLabels)).height, 36);
  });

  testWidgets('Griff sitzt mittig in der Zeile', (tester) async {
    await _pump(tester, _Harness(initialDay: DateTime(2026, 12, 1)));
    final row = tester.getRect(find.byType(CalendarHandleLabels));
    final grip = tester.getRect(find.byType(CalendarHandleGrip));
    expect(grip.size, const Size(36, 5));
    expect(grip.center.dy, closeTo(row.center.dy, 0.01));
    expect(grip.center.dx, closeTo(row.center.dx, 0.01));
  });

  testWidgets('Keine Knöpfe, Ripples, Hintergründe oder Rahmen', (
    tester,
  ) async {
    await _pump(tester, _Harness(initialDay: DateTime(2026, 12, 1)));
    final row = find.byType(CalendarHandleLabels);
    for (final type in [
      InkWell,
      InkResponse,
      Ink,
      Material,
      TextButton,
      IconButton,
      ColoredBox,
    ]) {
      expect(
        find.descendant(of: row, matching: find.byType(type)),
        findsNothing,
        reason: '$type',
      );
    }
    // Einzige Fläche mit Dekoration ist der Griffstrich selbst.
    expect(
      find.descendant(of: row, matching: find.byType(DecoratedBox)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(CalendarHandleGrip),
        matching: find.byType(DecoratedBox),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Dezember: links November, rechts Januar ohne Jahr', (
    tester,
  ) async {
    await _pump(tester, _Harness(initialDay: DateTime(2026, 12, 1)));
    expect(find.text('November'), findsOneWidget);
    expect(find.text('Januar'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(find.bySemanticsLabel('Zum November wechseln'), findsOneWidget);
    expect(find.bySemanticsLabel('Zum Januar wechseln'), findsOneWidget);
  });

  testWidgets('Januar: links Dezember', (tester) async {
    await _pump(tester, _Harness(initialDay: DateTime(2027, 1, 1)));
    expect(find.text('Dezember'), findsOneWidget);
    expect(find.text('Februar'), findsOneWidget);
  });

  testWidgets('Tippen wechselt genau einen Monat, Namen folgen', (
    tester,
  ) async {
    final calls = <int>[];
    var handleTaps = 0;
    await _pump(
      tester,
      _Harness(
        initialDay: DateTime(2026, 12, 1),
        onNavigate: calls.add,
        onHandleTap: () => handleTaps++,
      ),
    );
    await tester.tap(find.bySemanticsLabel('Zum Januar wechseln'));
    await tester.pumpAndSettle();
    expect(find.text('Dezember'), findsOneWidget);
    expect(find.text('Februar'), findsOneWidget);

    // Ganz außen in der Hälfte tippen reicht auch.
    final left = _labelRect(tester, 'Zum Dezember wechseln');
    await tester.tapAt(left.centerLeft + const Offset(1, 0));
    await tester.tapAt(left.centerRight - const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(calls, [1, -1, -1]);
    expect(find.text('Oktober'), findsOneWidget);
    expect(handleTaps, 0);
  });

  testWidgets('Griff ist nicht Teil der Tippflächen', (tester) async {
    final calls = <int>[];
    var handleTaps = 0;
    await _pump(
      tester,
      _Harness(
        initialDay: DateTime(2026, 12, 1),
        onNavigate: calls.add,
        onHandleTap: () => handleTaps++,
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(CalendarHandleGrip)));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(handleTaps, 1);
  });

  testWidgets('Vertikales Ziehen nur am Griff', (tester) async {
    var verticalDrags = 0;
    await _pump(
      tester,
      _Harness(
        initialDay: DateTime(2026, 12, 1),
        onVerticalDrag: () => verticalDrags++,
      ),
    );
    await tester.dragFrom(
      _labelRect(tester, 'Zum Januar wechseln').center,
      const Offset(0, 60),
    );
    await tester.dragFrom(
      _labelRect(tester, 'Zum November wechseln').center,
      const Offset(0, -60),
    );
    await tester.pumpAndSettle();
    expect(verticalDrags, 0);
    expect(find.text('November'), findsOneWidget);
    await tester.dragFrom(
      tester.getCenter(find.byType(CalendarHandleGrip)),
      const Offset(0, 60),
    );
    await tester.pumpAndSettle();
    expect(verticalDrags, greaterThan(0));
  });

  testWidgets('Kein horizontales Wischen an der Zeile', (tester) async {
    final calls = <int>[];
    await _pump(
      tester,
      _Harness(initialDay: DateTime(2026, 12, 1), onNavigate: calls.add),
    );
    await tester.flingFrom(
      _labelRect(tester, 'Zum Januar wechseln').center,
      const Offset(-80, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });

  testWidgets('Wochenformat zeigt KW', (tester) async {
    final calls = <int>[];
    await _pump(
      tester,
      _Harness(
        initialDay: DateTime(2026, 11, 18),
        weekFormat: true,
        onNavigate: calls.add,
      ),
    );
    expect(find.text('KW 46'), findsOneWidget);
    expect(find.text('KW 48'), findsOneWidget);
    expect(find.bySemanticsLabel('Zur Woche 48 wechseln'), findsOneWidget);
    await tester.tap(find.text('KW 46'));
    await tester.pumpAndSettle();
    expect(calls, [-1]);
    expect(find.text('KW 45'), findsOneWidget);
    expect(find.text('KW 47'), findsOneWidget);
  });

  testWidgets('Am Rand des Kalenderbereichs entfällt die Beschriftung', (
    tester,
  ) async {
    await _pump(tester, _Harness(initialDay: kCalendarTableFirstDay));
    expect(find.bySemanticsLabel(RegExp('Dezember')), findsNothing);
    expect(find.bySemanticsLabel('Zum Februar wechseln'), findsOneWidget);
  });

  for (final width in [320.0, 360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 2.0, 3.12]) {
      testWidgets('${width.toInt()} dp, Schrift x$scale: alle Monate passen', (
        tester,
      ) async {
        await _pump(
          tester,
          _Harness(initialDay: DateTime(2026, 1, 1)),
          width: width,
          textScale: scale,
        );
        for (var month = 1; month <= 12; month++) {
          final row = tester.getRect(find.byType(CalendarHandleLabels));
          expect(row.height, CalendarHandleLabels.rowHeight);
          for (final text in find.byType(Text).evaluate()) {
            final widget = text.widget as Text;
            expect(widget.overflow, isNot(TextOverflow.ellipsis));
            final rect = tester.getRect(find.byWidget(widget));
            expect(row.contains(rect.topLeft), isTrue, reason: widget.data);
            expect(
              rect.right <= row.right + 0.01 && rect.bottom <= row.bottom,
              isTrue,
              reason: widget.data,
            );
          }
          // Pfeile behalten 14 dp, auch bei großer Schrift.
          expect(
            tester.getSize(find.byIcon(Icons.chevron_left)),
            const Size.square(CalendarHandleLabels.iconSize),
          );
          // Pfeile bündig mit den Rasterkanten.
          expect(
            tester.getRect(find.byIcon(Icons.chevron_left)).left,
            closeTo(CalendarHandleLabels.horizontalInset, 0.01),
          );
          expect(
            tester.getRect(find.byIcon(Icons.chevron_right)).right,
            closeTo(width - CalendarHandleLabels.horizontalInset, 0.01),
          );
          // Beschriftungen überlappen den Griff-Slot nicht.
          final handle = tester.getCenter(find.byType(CalendarHandleGrip));
          expect(
            _labelRect(
              tester,
              CalendarHandleLabels.semanticLabelFor(
                DateTime(2026, month),
                weekFormat: false,
                offset: 1,
              ),
            ).left,
            closeTo(handle.dx + CalendarHandleLabels.handleSlotWidth / 2, 0.01),
          );
          await tester.tap(
            find.bySemanticsLabel(
              CalendarHandleLabels.semanticLabelFor(
                DateTime(2026, month),
                weekFormat: false,
                offset: 1,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);
          await tester.pumpAndSettle();
        }
      });
    }
  }
}
