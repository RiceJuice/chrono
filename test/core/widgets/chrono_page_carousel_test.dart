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
  final dots = find.byKey(const ValueKey('chrono_page_dot'));
  final activeDot = find.byKey(const ValueKey('chrono_page_dot_active'));

  testWidgets('ein Punkt je Seite, genau einer aktiv', (tester) async {
    await tester.pumpWidget(_host(count: 3));
    expect(dots, findsNWidgets(2));
    expect(activeDot, findsOneWidget);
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

  testWidgets('kein Überscroll an der ersten und letzten Seite', (
    tester,
  ) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(count: 2, controller: controller));
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(controller.page, 0);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(controller.page, 1);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(controller.page, 1);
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
    expect(activeDot, findsOneWidget);
  });
}
