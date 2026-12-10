import 'package:chronoapp/features/exams/presentation/exam_actions.dart';
import 'package:chronoapp/features/homework/presentation/widgets/swipe_to_delete_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('long press exposes edit and delete like homework', (
    tester,
  ) async {
    var edits = 0;
    var deletes = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(
          body: ExamActions(
            title: 'Mathematik',
            onEdit: () => edits++,
            onDelete: () async {
              deletes++;
              return true;
            },
            child: const ListTile(title: Text('Mathematik')),
          ),
        ),
      ),
    );
    expect(find.byType(SwipeToDeleteRow), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    await tester.longPress(find.text('Mathematik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bearbeiten'));
    await tester.pumpAndSettle();
    expect(edits, 1);
    await tester.longPress(find.text('Mathematik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    expect(deletes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('left swipe uses the homework delete interaction', (
    tester,
  ) async {
    var deletes = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(
          body: ExamActions(
            title: 'Mathematik',
            onEdit: () {},
            onDelete: () async {
              deletes++;
              return true;
            },
            child: const ListTile(title: Text('Mathematik')),
          ),
        ),
      ),
    );
    await tester.drag(find.text('Mathematik'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(deletes, 1);
    expect(tester.takeException(), isNull);
  });
}
