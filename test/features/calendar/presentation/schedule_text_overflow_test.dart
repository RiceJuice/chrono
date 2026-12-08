import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_expandable_text.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/event_modal_sticky_header.dart';
import 'package:flutter/material.dart';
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
}
