import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/event_editor/domain/calendar_event_form_state.dart';
import 'package:chronoapp/features/calendar/event_editor/presentation/widgets/sections/event_extra_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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
            descriptionController: TextEditingController(),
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

  testWidgets(
    'ganze Zeile ist antippbar (Android und iOS)',
    (tester) async {
      CalendarEventFormState? changed;
      await tester.pumpWidget(
        _host(_state(CalendarEntryType.event), (s) => changed = s),
      );
      await tester.tap(find.text('Konzert- oder Reisetermin'));
      expect(changed?.isTrip, isTrue);

      changed = null;
      await tester.pumpWidget(
        _host(
          _state(CalendarEntryType.event, isTrip: true),
          (s) => changed = s,
        ),
      );
      await tester.tap(find.text('Konzert- oder Reisetermin'));
      expect(changed?.isTrip, isFalse);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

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
    final node = tester.getSemantics(
      find.bySemanticsLabel('Konzert- oder Reisetermin'),
    );
    final data = node.getSemanticsData();
    expect(data.label, 'Konzert- oder Reisetermin');
    // ignore: deprecated_member_use
    expect(data.hasFlag(SemanticsFlag.hasToggledState), isTrue);
    // ignore: deprecated_member_use
    expect(data.hasFlag(SemanticsFlag.isToggled), isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
