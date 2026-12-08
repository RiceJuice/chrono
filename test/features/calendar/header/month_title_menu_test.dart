import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_navigation.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_picker_overlay.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_title_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  group('Tag im Monat bleibt erhalten (R01a-A)', () {
    test('31. → 30. bzw. 28.', () {
      expect(
        dayInMonthKeepingDay(DateTime(2026, 10, 31), 2026, 11),
        DateTime(2026, 11, 30),
      );
      expect(
        dayInMonthKeepingDay(DateTime(2027, 1, 31), 2027, 2),
        DateTime(2027, 2, 28),
      );
      expect(
        dayInMonthKeepingDay(DateTime(2026, 11, 14), 2027, 1),
        DateTime(2027, 1, 14),
      );
    });
  });

  group('Titelgröße nach Breite (R01a-A)', () {
    for (final width in [320.0, 360.0, 393.0, 430.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('$width dp, Schrift x$scale: kein Überlauf', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          double? usedFontSize;
          for (final month in ['September', 'Mai']) {
            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.light,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 800),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: Scaffold(
                    appBar: AppBar(
                      title: CalendarMonthTitleButton(
                        monthName: month,
                        isOpen: false,
                        onPressed: () {},
                        baseStyle: AppTheme.light.textTheme.headlineLarge,
                        transitionBuilder: (child) => child,
                      ),
                      actions: [
                        for (final icon in [
                          Icons.view_day_outlined,
                          Icons.add,
                          Icons.tune,
                          Icons.search,
                        ])
                          IconButton(onPressed: () {}, icon: Icon(icon)),
                      ],
                    ),
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
            final text = tester.widget<Text>(find.text(month));
            expect(text.overflow, isNot(TextOverflow.ellipsis));
            final size = text.style!.fontSize!;
            expect(size, greaterThanOrEqualTo(16));
            // Gleiche Größe für alle Monate.
            usedFontSize ??= size;
            expect(size, usedFontSize);
            // Titel und Symbol liegen vollständig vor den Aktionen.
            final titleRight = tester
                .getRect(find.byIcon(Icons.expand_more))
                .right;
            final actionsLeft = tester
                .getRect(find.byIcon(Icons.view_day_outlined))
                .left;
            expect(titleRight, lessThanOrEqualTo(actionsLeft));
          }
        });
      }
    }
  });

  group('Monatsmenü (R01a-A)', () {
    Future<List<Object>> pumpOverlay(WidgetTester tester) async {
      final calls = <Object>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: CalendarMonthPickerOverlay(
              isOpen: true,
              displayedMonth: DateTime(2026, 11),
              today: DateTime(2026, 11, 29),
              onClose: () => calls.add('close'),
              onMonthSelected: (y, m) => calls.add(DateTime(y, m)),
              onTodaySelected: () => calls.add('today'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return calls;
    }

    testWidgets('Monat in 2 Monaten Abstand mit einem Tipp im Menü', (
      tester,
    ) async {
      final calls = await pumpOverlay(tester);
      expect(find.text('2026'), findsOneWidget);
      // Januar liegt im Folgejahr: Jahr weiter, dann Monat.
      await tester.tap(find.byTooltip('Folgejahr'));
      await tester.pumpAndSettle();
      expect(find.text('2027'), findsOneWidget);
      await tester.tap(find.text('Jan.'));
      expect(calls, [DateTime(2027, 1)]);
    });

    testWidgets('Heute und Tippen außerhalb', (tester) async {
      final calls = await pumpOverlay(tester);
      await tester.tap(find.text('Heute'));
      await tester.tapAt(const Offset(5, 590));
      expect(calls, ['today', 'close']);
    });

    testWidgets('Panel ist höchstens 320 dp breit und am Rand geklemmt', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpOverlay(tester);
      final panel = tester.getRect(find.byType(DecoratedBox).last);
      expect(panel.width, lessThanOrEqualTo(320 - 32));
      expect(panel.left, greaterThanOrEqualTo(0));
      expect(panel.right, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
    });

    test('Monate außerhalb des Kalenderbereichs sind gesperrt', () {
      expect(isCalendarMonthInRange(DateTime(2017, 12)), isFalse);
      expect(isCalendarMonthInRange(DateTime(2026, 11)), isTrue);
      expect(isCalendarMonthInRange(DateTime(2040, 1)), isFalse);
    });
  });
}
