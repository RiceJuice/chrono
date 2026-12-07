import 'package:chronoapp/features/homework/presentation/widgets/swipe_to_delete_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(TargetPlatform platform, Future<bool> Function() onDelete) {
  return MaterialApp(
    theme: ThemeData(platform: platform),
    home: Scaffold(
      body: ListView(
        children: [
          SwipeToDeleteRow(
            onDelete: onDelete,
            child: const SizedBox(height: 64, child: Text('Aufgabe')),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('iOS: short swipe opens button, tap deletes', (tester) async {
    final semantics = tester.ensureSemantics();
    var calls = 0;
    await tester.pumpWidget(
      _app(TargetPlatform.iOS, () async {
        calls++;
        return true;
      }),
    );

    await tester.drag(find.byType(SwipeToDeleteRow), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.bySemanticsLabel('Löschen'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Löschen'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    semantics.dispose();
  });

  testWidgets('iOS: full swipe deletes on release', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(TargetPlatform.iOS, () async {
        calls++;
        return true;
      }),
    );

    await tester.drag(find.byType(SwipeToDeleteRow), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('Android: small swipe snaps back without deleting', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(TargetPlatform.android, () async {
        calls++;
        return true;
      }),
    );

    await tester.timedDrag(
      find.byType(SwipeToDeleteRow),
      const Offset(-60, 0),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.getTopLeft(find.text('Aufgabe')).dx, 0);
  });

  testWidgets('Android: failed delete restores the row', (tester) async {
    await tester.pumpWidget(_app(TargetPlatform.android, () async => false));

    await tester.drag(find.byType(SwipeToDeleteRow), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Aufgabe')).dx, 0);
    expect(tester.getSize(find.byType(SwipeToDeleteRow)).height, 64);
  });
}
