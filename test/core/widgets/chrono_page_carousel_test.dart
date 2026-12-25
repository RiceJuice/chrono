import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/widgets/chrono_page_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({
  int count = 3,
  int initialPage = 0,
  PageController? controller,
  ValueChanged<int>? onPageChanged,
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: SizedBox(
        width: 400,
        height: 500,
        child: ChronoPageCarousel(
          itemCount: count,
          initialPage: initialPage,
          controller: controller,
          onPageChanged: onPageChanged,
          itemBuilder: (context, index) => Center(child: Text('Seite-$index')),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('zeigt die Startseite, keine Seitenpunkte', (tester) async {
    await tester.pumpWidget(_host(count: 3, initialPage: 2));
    expect(find.text('Seite-2'), findsOneWidget);
    expect(find.text('Seite-0'), findsNothing);
  });

  testWidgets('bei einer Seite kein Wischen', (tester) async {
    await tester.pumpWidget(_host(count: 1));
    expect(find.text('Seite-0'), findsOneWidget);
    final view = tester.widget<PageView>(find.byType(PageView));
    expect(view.physics, isA<NeverScrollableScrollPhysics>());
  });

  testWidgets('Wischen wechselt die Seite und meldet sie', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(_host(count: 3, onPageChanged: changes.add));
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(changes, [1]);
    expect(find.text('Seite-1'), findsOneWidget);
  });

  testWidgets('externer Controller blättert programmatisch', (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(count: 3, controller: controller));
    controller.jumpToPage(2);
    await tester.pumpAndSettle();
    expect(find.text('Seite-2'), findsOneWidget);
  });

  testWidgets('Android: kein Überscroll am Rand, nichts nach außen', (
    tester,
  ) async {
    var leaked = 0;
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      NotificationListener<ScrollNotification>(
        onNotification: (_) {
          leaked++;
          return false;
        },
        child: _host(
          count: 2,
          controller: controller,
          theme: AppTheme.light.copyWith(platform: TargetPlatform.android),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(
      controller.position.pixels,
      0,
      reason: 'Clamping: nie vor der ersten Seite',
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.page, 0);
    expect(leaked, 0);
  });

  testWidgets('iOS: federt am Rand, nichts nach außen', (tester) async {
    var leaked = 0;
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      NotificationListener<ScrollNotification>(
        onNotification: (_) {
          leaked++;
          return false;
        },
        child: _host(
          count: 2,
          controller: controller,
          theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(
      controller.position.pixels,
      lessThan(0),
      reason: 'Federn über den Rand',
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.page, 0);
    expect(leaked, 0);
  });

  testWidgets('nur die aktive Seite ist in der Semantik', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(count: 2));
    expect(find.semantics.byLabel('Seite-0'), findsOneWidget);
    expect(find.semantics.byLabel('Seite-1'), findsNothing);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Seite-0'), findsNothing);
    expect(find.semantics.byLabel('Seite-1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('horizontale Scroll-Meldungen werden nicht weitergereicht', (
    tester,
  ) async {
    var leaked = 0;
    await tester.pumpWidget(
      NotificationListener<ScrollNotification>(
        onNotification: (_) {
          leaked++;
          return false;
        },
        child: _host(count: 2),
      ),
    );
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(leaked, 0);
  });

  testWidgets('dunkles Theme baut ohne Fehler', (tester) async {
    await tester.pumpWidget(_host(count: 2, theme: AppTheme.dark));
    expect(tester.takeException(), isNull);
  });
}
