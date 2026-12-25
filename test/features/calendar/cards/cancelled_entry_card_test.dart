import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/event_schedules_providers.dart';
import 'package:chronoapp/features/calendar/presentation/theme/calendar_presentation_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/calendar_entry_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(const {}));

  for (final dark in [false, true]) {
    for (final type in [CalendarEntryType.event, CalendarEntryType.choir]) {
      for (final weekHeight in [null, 80.0, 30.0]) {
        testWidgets('ausgefallen: $type, Wochenraster $weekHeight, '
            'dunkel $dark', (tester) async {
          final semantics = tester.ensureSemantics();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                eventIdsWithSchedulesProvider.overrideWith(
                  (ref) => Stream.value(const <String>{}),
                ),
              ],
              child: MaterialApp(
                theme: dark ? AppTheme.dark : AppTheme.light,
                home: Scaffold(
                  body: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 360,
                      height: weekHeight,
                      child: CalendarEntryCard(
                        entry: CalendarEntry(
                          id: 'a',
                          eventName: 'Probe',
                          startTime: DateTime(2030, 7, 11, 19),
                          endTime: DateTime(2030, 7, 11, 21),
                          accentColor: const Color(0xFF29509E),
                          type: type,
                          isCancelled: true,
                        ),
                        showTimeColumn: weekHeight == null,
                        weekGridCompact: weekHeight != null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          final context = tester.element(find.byType(CalendarEntryCard));
          final colors = [
            for (final onDark in [false, true])
              CalendarPresentationTheme.cancelledTextColor(
                context,
                onDarkBackground: onDark,
              ),
          ];
          final struck = <TextStyle>[];
          for (final text in tester.widgetList<RichText>(
            find.byType(RichText),
          )) {
            text.text.visitChildren((span) {
              final style = span.style;
              if (style?.decoration == TextDecoration.lineThrough) {
                struck.add(style!);
              }
              return true;
            });
          }
          expect(struck, isNotEmpty);
          expect(colors, contains(struck.first.color));
          expect(
            find.bySemanticsLabel(RegExp('Probe, fällt aus')),
            findsWidgets,
          );
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }
  }
}
