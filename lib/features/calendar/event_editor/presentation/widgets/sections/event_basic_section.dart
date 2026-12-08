import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/calendar_entry.dart';
import '../../../domain/calendar_event_form_state.dart';
import '../event_form_island.dart';
import '../event_form_menu_row.dart';
import 'event_form_text_field.dart';
import 'event_subject_section.dart';

const _typeLabels = <CalendarEntryType, String>{
  CalendarEntryType.lesson: 'Stunde',
  CalendarEntryType.meal: 'Essen',
  CalendarEntryType.event: 'Event',
  CalendarEntryType.choir: 'Chor',
  CalendarEntryType.breakType: 'Ferien/Feiertag',
};

/// Titel und Ort wie im Apple-Kalender als erste Gruppe.
class EventBasicSection extends StatelessWidget {
  const EventBasicSection({
    super.key,
    required this.eventNameController,
    required this.locationController,
    this.showRequiredHints = false,
  });

  final TextEditingController eventNameController;
  final TextEditingController locationController;
  final bool showRequiredHints;

  @override
  Widget build(BuildContext context) {
    return EventFormIsland(
      children: [
        EventFormTextField(
          hint: showRequiredHints ? 'Titel (Pflicht)' : 'Titel',
          controller: eventNameController,
          textInputAction: TextInputAction.next,
        ),
        EventFormTextField(
          hint: 'Ort',
          controller: locationController,
          textInputAction: TextInputAction.next,
        ),
      ],
    );
  }
}

/// Art des Termins: Typ, Fach (bei Serien-Stunden) und Ernaehrung.
class EventKindSection extends StatelessWidget {
  const EventKindSection({
    super.key,
    required this.state,
    required this.onChanged,
  });

  final CalendarEventFormState state;
  final ValueChanged<CalendarEventFormState> onChanged;

  static List<BackendDiet> get _dietOptions =>
      BackendDiet.values.where((v) => v != BackendDiet.unknown).toList();

  bool get _showsSubject =>
      state.type == CalendarEntryType.lesson && state.isRecurringEntry;

  @override
  Widget build(BuildContext context) {
    return EventFormIsland(
      header: 'Art',
      children: [
        EventFormMenuRow<CalendarEntryType>(
          label: 'Typ',
          options: [
            for (final type in CalendarEntryType.values)
              EventFormMenuOption(value: type, label: _typeLabels[type]!),
          ],
          selected: state.type,
          onSelected: (nextType) {
            if (nextType == null) return;
            onChanged(
              state.copyWith(
                type: nextType,
                clearSubjectId: nextType != CalendarEntryType.lesson,
              ),
            );
          },
        ),
        if (_showsSubject)
          EventSubjectMenuRow(state: state, onChanged: onChanged),
        EventFormMenuRow<BackendDiet>(
          label: 'Ernährung',
          noneLabel: 'Keine Angabe',
          options: [
            for (final diet in _dietOptions)
              EventFormMenuOption(value: diet, label: diet.displayLabel),
          ],
          selected: state.diet == BackendDiet.unknown ? null : state.diet,
          onSelected: (diet) {
            onChanged(state.copyWith(diet: diet ?? BackendDiet.unknown));
          },
        ),
      ],
    );
  }
}
