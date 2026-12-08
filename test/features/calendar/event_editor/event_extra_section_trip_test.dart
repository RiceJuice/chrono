import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/event_editor/domain/calendar_event_form_state.dart';
import 'package:chronoapp/features/calendar/event_editor/presentation/widgets/sections/event_extra_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  CalendarEventFormState state,
  ValueChanged<CalendarEventFormState> onChanged, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: SingleChildScrollView(
          child: EventExtraSection(
            state: state,
            onChanged: onChanged,
            noteController: TextEditingController(),
          ),
        ),
      ),
    ),
  );
}

CalendarEventFormState _state(CalendarEntryType type, {bool isTrip = false}) {
  return CalendarEventFormState(
    eventName: 'x',
    type: type,
    startTime: DateTime.utc(2026, 7, 12, 14),
    endTime: DateTime.utc(2026, 7, 12, 16),
    isTrip: isTrip,
  );
}

void main() {
  testWidgets('Schalter erscheint nur für Typ event und schaltet is_trip', (
    tester,
  ) async {
    CalendarEventFormState? changed;
    await tester.pumpWidget(
      _host(_state(CalendarEntryType.event), (s) => changed = s),
    );
    expect(find.text('Konzert- oder Reisetermin'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    expect(changed?.isTrip, isTrue);

    await tester.pumpWidget(_host(_state(CalendarEntryType.choir), (_) {}));
    expect(find.text('Konzert- oder Reisetermin'), findsNothing);
  });

  testWidgets('Semantik, dunkles Theme und große Schrift', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        _state(CalendarEntryType.event, isTrip: true),
        (_) {},
        brightness: Brightness.dark,
        textScale: 2.5,
      ),
    );
    expect(
      tester.getSemantics(find.byType(Switch)),
      matchesSemantics(
        label: 'Konzert- oder Reisetermin',
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
        hasFocusAction: true,
        isEnabled: true,
        hasEnabledState: true,
        isFocusable: true,
      ),
    );
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
