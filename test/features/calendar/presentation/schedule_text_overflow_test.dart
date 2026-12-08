import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_expandable_text.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/event_modal_sticky_header.dart';
import 'package:chronoapp/core/theme/app_color_schemes.dart';
import 'package:chronoapp/features/calendar/domain/models/event_schedule.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_schedule_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _short = 'Kurzer Text.';
final _long = List.filled(
  12,
  'Dieser Ablauf enthält einen langen Beschreibungstext mit vielen Wörtern.',
).join(' ');

Widget _host(Widget child, double scale, {double width = 220}) {
  return MaterialApp(
    theme: ThemeData(fontFamily: 'Roboto'),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SingleChildScrollView(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
}

String _plain(WidgetTester tester) {
  final buffer = StringBuffer();
  for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
    buffer.write(w.text.toPlainText());
  }
  return buffer.toString();
}

void main() {
  for (final scale in [1.0, 1.5, 2.0]) {
    group('BottomModalExpandableTextSection scale $scale', () {
      testWidgets('kurzer Text: kein Mehr anzeigen, vollständig', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            BottomModalExpandableTextSection(
              text: _short,
              bodyStyle: const TextStyle(fontSize: 15, height: 1.4),
            ),
            scale,
          ),
        );
        expect(_plain(tester), contains(_short));
        expect(_plain(tester), isNot(contains('Mehr anzeigen')));
        final rich = tester.widget<RichText>(find.byType(RichText));
        expect(rich.maxLines, isNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets('langer Text: eingeklappt mit Link, aufklappbar', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            BottomModalExpandableTextSection(
              text: _long,
              bodyStyle: const TextStyle(fontSize: 15, height: 1.4),
            ),
            scale,
          ),
        );
        expect(_plain(tester), contains('Mehr anzeigen'));
        expect(_plain(tester), isNot(contains(_long)));
        // Der Link muss in den zwei sichtbaren Zeilen liegen.
        final rich = tester.widget<RichText>(find.byType(RichText));

        final painter = TextPainter(
          text: rich.text,
          textDirection: TextDirection.ltr,
          textScaler: rich.textScaler,
          maxLines: rich.maxLines,
        )..layout(maxWidth: 220);
        expect(rich.maxLines, isNotNull);
        expect(painter.didExceedMaxLines, isFalse);

        await tester.tapOnText(find.textRange.ofSubstring('Mehr anzeigen'));
        await tester.pumpAndSettle();
        expect(_plain(tester), contains(_long));
        expect(_plain(tester), contains('Weniger anzeigen'));
        expect(tester.takeException(), isNull);
      });
    });
  }

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('Sticky-Header zeigt langen Titel vollständig (Skala $scale)', (
      tester,
    ) async {
      const title =
          'Ein sehr langer Veranstaltungstitel der mehrere Zeilen benötigt '
          'und nicht abgeschnitten werden darf';
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SizedBox(
                width: 260,
                child: CustomScrollView(
                  slivers: [
                    EventModalStickyHeaderSliver(
                      backgroundColor: Colors.white,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(title, key: Key('title')),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 1000)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final titleBox = tester.getRect(find.byKey(const Key('title')));
      final headerBox = tester.getRect(find.byType(ColoredBox).first);
      expect(headerBox.bottom, greaterThanOrEqualTo(titleBox.bottom));
      expect(tester.takeException(), isNull);
    });
  }

  for (final c in [(1.0, 360.0), (2.0, 220.0)]) {
    testWidgets('geerbter DefaultTextStyle (Laufweite): Link sichtbar, nichts '
        'abgeschnitten (Skala ${c.$1}, Breite ${c.$2})', (tester) async {
      await tester.pumpWidget(
        _host(
          DefaultTextStyle(
            style: const TextStyle(
              letterSpacing: 1.5,
              fontFamily: 'Roboto',
              fontSize: 17,
            ),
            child: BottomModalExpandableTextSection(
              text: _long,
              bodyStyle: const TextStyle(height: 1.4),
            ),
          ),
          c.$1,
          width: c.$2,
        ),
      );
      final para = tester.renderObject<RenderParagraph>(find.byType(RichText));
      expect(para.didExceedMaxLines, isFalse);
      expect(_plain(tester), contains('Mehr anzeigen'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Fetter Text: Gewicht bei Messung und Darstellung gleich', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(boldText: true),
          child: Scaffold(
            body: SizedBox(
              width: 220,
              child: BottomModalExpandableTextSection(
                text: _long,
                bodyStyle: const TextStyle(fontSize: 15),
              ),
            ),
          ),
        ),
      ),
    );
    final rich = tester.widget<RichText>(find.byType(RichText));
    expect(rich.text.style?.fontWeight, FontWeight.bold);
    final para = tester.renderObject<RenderParagraph>(find.byType(RichText));
    expect(para.didExceedMaxLines, isFalse);
    expect(_plain(tester), contains('Mehr anzeigen'));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('Ablaufkarte: langer Ort vollständig (Skala $scale)', (
      tester,
    ) async {
      const location =
          'Konzertsaal im Hauptgebäude, Eingang Nord, zweiter Stock links';
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 300,
                    child: BottomModalScheduleSection(
                      eventLayout: true,
                      schedules: [
                        EventSchedule(
                          id: 's1',
                          eventId: 'e1',
                          title: 'Probe',
                          startTime: DateTime(2026, 1, 1, 10),
                          location: location,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final para = tester.renderObject<RenderParagraph>(find.text(location));
      expect(para.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Linkfarbe hat mindestens 4,5:1 auf dem Sheet (hell, dunkel)', (
    tester,
  ) async {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
    }

    for (final scheme in [
      AppColorSchemes.lightScheme(),
      AppColorSchemes.darkScheme(),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: Scaffold(
            body: BottomModalExpandableTextSection(
              text: _long,
              bodyStyle: const TextStyle(fontSize: 15),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rich = tester.widget<RichText>(find.byType(RichText));
      final link = (rich.text as TextSpan).children!.last as TextSpan;
      final sheet = Color.lerp(
        scheme.surface,
        scheme.surfaceContainerHigh,
        0.5,
      )!;
      expect(contrast(link.style!.color!, sheet), greaterThan(4.5));
    }
  });
}
