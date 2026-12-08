import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/widgets/chrono_page_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({
  int count = 3,
  int initialPage = 0,
  double viewportFraction = 1,
  PageController? controller,
  ValueChanged<int>? onPageChanged,
  ThemeData? theme,
  bool respectBottomSafeArea = true,
  String Function(int, int)? pageLabelBuilder,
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
          viewportFraction: viewportFraction,
          neighborScale: viewportFraction < 1 ? 0.94 : 1,
          onPageChanged: onPageChanged,
          respectBottomSafeArea: respectBottomSafeArea,
          pageLabelBuilder: pageLabelBuilder,
          itemBuilder: (context, index) => Center(child: Text('Seite-$index')),
        ),
      ),
    ),
  );
}

Finder _pageValue(String value) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.value == value,
);

void main() {
  final dots = find.byWidgetPredicate((w) {
    final key = w.key;
    return key is ValueKey<String> && key.value.startsWith('chrono_page_dot_');
  });
  // Aktiver Punkt = breiter Punkt (24 statt 12).
  Finder dot(int index) => find.byKey(ValueKey('chrono_page_dot_$index'));
  double dotWidth(WidgetTester tester, int index) =>
      tester.getSize(dot(index)).width;

  testWidgets('ein Punkt je Seite, genau einer aktiv', (tester) async {
    await tester.pumpWidget(_host(count: 3));
    expect(dots, findsNWidgets(3));
    expect(dotWidth(tester, 0), 24);
    expect(dotWidth(tester, 1), 12);
    expect(dotWidth(tester, 2), 12);
  });

  testWidgets('bei einer Seite keine Punkte', (tester) async {
    await tester.pumpWidget(_host(count: 1));
    expect(
      find.byKey(const ValueKey('chrono_page_carousel_dots')),
      findsNothing,
    );
    expect(find.text('Seite-0'), findsOneWidget);
  });

  testWidgets('aktive Seite folgt dem Wischen', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(_host(count: 3, onPageChanged: changes.add));
    final semantics = tester.ensureSemantics();
    expect(_pageValue('Seite 1 von 3'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(changes, [1]);
    expect(_pageValue('Seite 2 von 3'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('initialPage wird respektiert', (tester) async {
    await tester.pumpWidget(_host(count: 3, initialPage: 2));
    final semantics = tester.ensureSemantics();
    expect(find.text('Seite-2'), findsOneWidget);
    expect(_pageValue('Seite 3 von 3'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Vorschau: Nachbarseite ist angeschnitten sichtbar', (
    tester,
  ) async {
    await tester.pumpWidget(_host(count: 2, viewportFraction: 0.9));
    expect(find.text('Seite-0'), findsOneWidget);
    expect(find.text('Seite-1'), findsOneWidget);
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
    await tester.pumpWidget(_host(count: 2, viewportFraction: 0.9));
    expect(find.text('Seite-1'), findsOneWidget);
    expect(find.semantics.byLabel('Seite-0'), findsOneWidget);
    expect(find.semantics.byLabel('Seite-1'), findsNothing);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Seite-0'), findsNothing);
    expect(find.semantics.byLabel('Seite-1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('pageLabelBuilder bestimmt den Semantik-Wert', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(count: 2, pageLabelBuilder: (p, t) => 'Gericht ${p + 1}/$t'),
    );
    expect(_pageValue('Gericht 1/2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Punkte liegen über dem unteren Systembereich', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pill = find.byKey(const ValueKey('chrono_page_carousel_dots'));

    await tester.pumpWidget(_host(count: 2));
    final withInset = tester.getRect(pill).bottom;
    await tester.pumpWidget(_host(count: 2, respectBottomSafeArea: false));
    final without = tester.getRect(pill).bottom;
    expect(without - withInset, 34);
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

  testWidgets('Seitenwechsel per Semantik (Increase/Decrease)', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(count: 3));
    tester.semantics.performAction(
      find.semantics.byLabel('Seitenwechsel'),
      SemanticsAction.increase,
    );
    await tester.pumpAndSettle();
    expect(_pageValue('Seite 2 von 3'), findsOneWidget);

    tester.semantics.performAction(
      find.semantics.byLabel('Seitenwechsel'),
      SemanticsAction.decrease,
    );
    await tester.pumpAndSettle();
    expect(_pageValue('Seite 1 von 3'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('dunkles Theme baut ohne Fehler', (tester) async {
    await tester.pumpWidget(_host(count: 2, theme: AppTheme.dark));
    expect(tester.takeException(), isNull);
    expect(dotWidth(tester, 0), 24);
  });
}
