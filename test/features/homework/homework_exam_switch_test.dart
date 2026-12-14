import 'package:chronoapp/features/homework/presentation/widgets/homework_exam_switch.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('section switch supports $brightness and large text', (
      tester,
    ) async {
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            platform: TargetPlatform.android,
            brightness: brightness,
          ),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Center(
              child: SizedBox(
                width: 320,
                child: HomeworkExamSwitch(
                  index: selected,
                  onChanged: (value) => selected = value,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Prüfungen'));
      expect(selected, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'switch is centered, as tall as the plus and does not overlap it',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 390,
                child: HomeworkPageHeader(
                  sectionSwitch: HomeworkExamSwitch(
                    index: 0,
                    onChanged: (_) {},
                  ),
                  onAddPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Hausaufgaben'), findsOneWidget);
      expect(find.text('Aufgaben'), findsNothing);
      final control = tester.getRect(find.byType(HomeworkExamSwitch));
      final plus = tester.getRect(find.byTooltip('Neue Hausaufgabe'));
      final header = tester.getRect(find.byType(HomeworkPageHeader));
      expect(control.right, lessThanOrEqualTo(plus.left));
      expect(control.center.dx, moreOrLessEquals(header.center.dx, epsilon: 1));
      expect(control.height, moreOrLessEquals(56, epsilon: 0.5));
      expect(control.center.dy, moreOrLessEquals(plus.center.dy, epsilon: 0.5));
      expect(tester.takeException(), isNull);
    },
  );
}
