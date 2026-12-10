import 'dart:math' as math;

import 'package:chronoapp/core/study/study_swipe_hint_section.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_swipe_hint_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_swipe_hint.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pageWidth = 400.0;
const _startPage = 5;
const _startPixels = _startPage * _pageWidth;

class _Harness {
  _Harness(this.container, this.controller);

  final ProviderContainer container;
  final PageController controller;

  double get pixels => controller.position.pixels;

  bool? get pending =>
      container.read(calendarSwipeHintPendingProvider).asData?.value;
}

Future<_Harness> _pump(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final controller = PageController(initialPage: _startPage);
  addTearDown(controller.dispose);
  final link = CalendarSwipeHintLink();
  await tester.pumpWidget(_app(container, controller, link));
  await tester.pump();
  return _Harness(container, controller);
}

Widget _app(
  ProviderContainer container,
  PageController controller,
  CalendarSwipeHintLink link, {
  bool reduceMotion = false,
  bool visible = true,
  bool covered = false,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(_pageWidth, 800),
          disableAnimations: reduceMotion,
        ),
        child: TickerMode(
          enabled: visible,
          child: Stack(
            children: [
              Center(
                child: SizedBox(
                  width: _pageWidth,
                  height: 100,
                  child: CalendarSwipeHint(
                    link: link,
                    child: Builder(
                      builder: (context) {
                        link.attach(controller);
                        return PageView.builder(
                          controller: controller,
                          itemBuilder: (_, index) => Text('Seite $index'),
                        );
                      },
                    ),
                  ),
                ),
              ),
              // Wie ein Sheet auf einem anderen Navigator: fängt Berührungen ab.
              if (covered)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Lässt die Zeit in einzelnen Frames laufen, wie auf dem Gerät.
Future<void> _frames(WidgetTester tester, int milliseconds) async {
  for (var t = 0; t < milliseconds; t += 16) {
    await tester.pump(Duration(milliseconds: math.min(16, milliseconds - t)));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('calendarSwipeHintPendingProvider', () {
    test('ist ohne gespeicherten Wert offen', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        await container.read(calendarSwipeHintPendingProvider.future),
        true,
      );
    });

    test('markDone speichert, reset öffnet wieder', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(calendarSwipeHintPendingProvider.future);
      final notifier = container.read(
        calendarSwipeHintPendingProvider.notifier,
      );

      await notifier.markDone();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(kCalendarSwipeHintDoneKey), true);
      expect(container.read(calendarSwipeHintPendingProvider).value, false);

      await notifier.reset();
      expect(prefs.containsKey(kCalendarSwipeHintDoneKey), false);
      expect(container.read(calendarSwipeHintPendingProvider).value, true);
    });

    test('gespeicherter Wert verhindert den Hinweis', () async {
      SharedPreferences.setMockInitialValues({kCalendarSwipeHintDoneKey: true});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        await container.read(calendarSwipeHintPendingProvider.future),
        false,
      );
    });
  });

  group('CalendarSwipeHint', () {
    testWidgets('startet nach 2 s, wackelt 1 s und endet auf der Seite', (
      tester,
    ) async {
      final h = await _pump(tester);
      expect(h.pending, true);

      await _frames(tester, 1900);
      expect(h.pixels, _startPixels);

      // Start nach 2 s, erster Ausschlag nach rechts (Nachbarwoche lugt).
      await _frames(tester, 150);
      await _frames(tester, 250);
      expect(h.pixels, greaterThan(_startPixels + 30));
      expect(h.pending, false);

      // Danach nach links.
      await _frames(tester, 400);
      expect(h.pixels, lessThan(_startPixels - 20));

      // Nach insgesamt rund 1 s zurück auf der Ausgangsseite.
      await _frames(tester, 400);
      await tester.pumpAndSettle();
      expect(h.pixels, _startPixels);
    });

    testWidgets('Berührung bricht das Wackeln sofort ab', (tester) async {
      final h = await _pump(tester);
      await _frames(tester, 2000);
      await _frames(tester, 200);
      expect(h.pixels, greaterThan(_startPixels));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PageView)),
      );
      final held = h.pixels;
      await _frames(tester, 300);
      expect(h.pixels, held);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(h.pixels, _startPixels);

      // Kein zweiter Anlauf.
      await _frames(tester, 3000);
      expect(h.pixels, _startPixels);
      expect(h.pending, false);
    });

    testWidgets('eigenes Wischen vor dem Start erledigt den Hinweis', (
      tester,
    ) async {
      final h = await _pump(tester);
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(h.pending, false);
      final page = h.pixels;
      expect(page, _startPixels + _pageWidth);

      await _frames(tester, 3000);
      expect(h.pixels, page);
    });

    testWidgets('wartet unsichtbar und startet 2 s nach dem Sichtbarwerden', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = PageController(initialPage: _startPage);
      addTearDown(controller.dispose);
      final link = CalendarSwipeHintLink();
      await tester.pumpWidget(
        _app(container, controller, link, visible: false),
      );
      await _frames(tester, 3000);
      expect(controller.position.pixels, _startPixels);

      await tester.pumpWidget(_app(container, controller, link));
      await _frames(tester, 1900);
      expect(controller.position.pixels, _startPixels);
      await _frames(tester, 150);
      await _frames(tester, 250);
      expect(controller.position.pixels, greaterThan(_startPixels));
      await tester.pumpAndSettle();
    });

    testWidgets('verdeckt kein Wackeln, danach 2 s nach dem Freigeben', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = PageController(initialPage: _startPage);
      addTearDown(controller.dispose);
      final link = CalendarSwipeHintLink();
      await tester.pumpWidget(_app(container, controller, link, covered: true));
      await _frames(tester, 3000);
      expect(controller.position.pixels, _startPixels);
      expect(
        container.read(calendarSwipeHintPendingProvider).asData?.value,
        true,
      );

      await tester.pumpWidget(_app(container, controller, link));
      await _frames(tester, 1700);
      expect(controller.position.pixels, _startPixels);
      await _frames(tester, 800);
      expect(controller.position.pixels, greaterThan(_startPixels));
      await tester.pumpAndSettle();
      expect(controller.position.pixels, _startPixels);
    });

    testWidgets('neuer Kalender während des Wackelns beendet es', (
      tester,
    ) async {
      final h = await _pump(tester);
      await _frames(tester, 2200);
      expect(h.pixels, greaterThan(_startPixels));

      final link = CalendarSwipeHintLink();
      final next = PageController(initialPage: _startPage);
      addTearDown(next.dispose);
      await tester.pumpWidget(_app(h.container, next, link));
      await tester.pumpAndSettle();
      expect(next.position.pixels, _startPixels);
      await _frames(tester, 3000);
      expect(next.position.pixels, _startPixels);
    });

    testWidgets('bei reduzierter Bewegung kein Wackeln', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = PageController(initialPage: _startPage);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          container,
          controller,
          CalendarSwipeHintLink(),
          reduceMotion: true,
        ),
      );
      await _frames(tester, 3000);
      expect(controller.position.pixels, _startPixels);
    });

    testWidgets('Reset im Studienmodus startet den Hinweis erneut', (
      tester,
    ) async {
      final h = await _pump(tester);
      await _frames(tester, 3000);
      await tester.pumpAndSettle();
      expect(h.pending, false);

      await h.container.read(calendarSwipeHintPendingProvider.notifier).reset();
      await tester.pump();
      await _frames(tester, 1900);
      expect(h.pixels, _startPixels);
      await _frames(tester, 150);
      await _frames(tester, 250);
      expect(h.pixels, greaterThan(_startPixels));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('Abschnitt im Studienmodus setzt den Hinweis zurück', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kCalendarSwipeHintDoneKey: true});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: StudySwipeHintSection())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bereits gezeigt oder selbst gewischt.'), findsOneWidget);

    await tester.tap(find.byKey(StudySwipeHintSection.resetTileKey));
    await tester.pumpAndSettle();
    expect(container.read(calendarSwipeHintPendingProvider).value, true);
    expect(find.textContaining('Bereit: 2 Sekunden'), findsOneWidget);
  });
}
