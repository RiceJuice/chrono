import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/event_editor/domain/calendar_event_form_state.dart';
import 'package:chronoapp/features/calendar/event_editor/presentation/widgets/sections/event_audience_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEventFormState _state({
  BackendChoir choir = BackendChoir.dkm,
  List<BackendChoir> additional = const [],
}) {
  return CalendarEventFormState(
    eventName: 'x',
    type: CalendarEntryType.event,
    startTime: DateTime.utc(2026, 7, 12, 14),
    endTime: DateTime.utc(2026, 7, 12, 16),
    choir: choir,
    additionalChoirs: additional,
  );
}

void main() {
  test('Hinweistext nennt weitere Chöre ohne den gewählten', () {
    expect(
      _state(
        additional: [BackendChoir.giehl, BackendChoir.dkm],
      ).additionalChoirsHint,
      'Weitere Chöre: Giehl (bleiben erhalten)',
    );
    expect(_state().additionalChoirsHint, isNull);
    expect(
      _state(
        choir: BackendChoir.unknown,
        additional: [BackendChoir.giehl],
      ).additionalChoirsHint,
      'Weitere Chöre: Giehl (bleiben erhalten)',
    );
  });

  testWidgets('Editor zeigt den Hinweis unter der Chor-Auswahl', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Scaffold(
            body: SingleChildScrollView(
              child: EventAudienceSection(
                state: _state(additional: [BackendChoir.giehl]),
                onChanged: (_) {},
                classOptions: const [],
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      find.text('Weitere Chöre: Giehl (bleiben erhalten)'),
      findsOneWidget,
    );
  });
}
