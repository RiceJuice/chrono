import 'package:chronoapp/core/theme/app_color_schemes.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_filter_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _opaque(Color fg, Color bg) => Color.alphaBlend(fg, bg);

BoxDecoration _decoration(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.descendant(
      of: find.byType(CalendarVisibilityMark),
      matching: find.byType(Container),
    ),
  );
  return box.decoration! as BoxDecoration;
}

void main() {
  for (final dark in [false, true]) {
    final scheme = dark
        ? AppColorSchemes.darkScheme()
        : AppColorSchemes.lightScheme();
    final rowColor = scheme.surfaceContainerHigh;
    final label = dark ? 'dunkel' : 'hell';

    Future<void> pump(WidgetTester tester, bool checked) {
      return tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: Scaffold(
            body: ColoredBox(
              color: rowColor,
              child: Center(child: CalendarVisibilityMark(checked: checked)),
            ),
          ),
        ),
      );
    }

    testWidgets('gesetzt und nicht gesetzt unterscheiden sich ($label)', (
      tester,
    ) async {
      await pump(tester, true);
      final on = _decoration(tester);
      expect(find.byIcon(Icons.check), findsOneWidget);
      await pump(tester, false);
      final off = _decoration(tester);
      expect(find.byIcon(Icons.check), findsNothing);

      expect(on.color, scheme.primary);
      expect(off.color, Colors.transparent);
      expect(on.color, isNot(off.color));
    });

    testWidgets('Ring hat mindestens 3:1 gegen die Zeilenfläche ($label)', (
      tester,
    ) async {
      for (final checked in [true, false]) {
        await pump(tester, checked);
        final border = (_decoration(tester).border! as Border).top.color;
        expect(_contrast(_opaque(border, rowColor), rowColor), greaterThan(3));
      }
    });

    testWidgets('Haken ist auf der Füllung gut lesbar ($label)', (
      tester,
    ) async {
      await pump(tester, true);
      final icon = tester.widget<Icon>(find.byIcon(Icons.check));
      expect(_contrast(icon.color!, scheme.primary), greaterThan(4.5));
    });
  }
}
