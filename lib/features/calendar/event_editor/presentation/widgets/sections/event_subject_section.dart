import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/calendar_subject.dart';
import '../../../../presentation/providers/subjects_providers.dart';
import '../../../domain/calendar_event_form_state.dart';
import '../event_form_island_row.dart';
import '../event_form_menu_row.dart';
import '../event_form_style.dart';

/// Fach-Auswahl fuer Serien-Stunden als Pull-down mit Fachfarbe.
class EventSubjectMenuRow extends ConsumerWidget {
  const EventSubjectMenuRow({
    super.key,
    required this.state,
    required this.onChanged,
  });

  final CalendarEventFormState state;
  final ValueChanged<CalendarEventFormState> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectsAsync = ref.watch(subjectsListProvider);
    final subjects = subjectsAsync.asData?.value ?? const <CalendarSubject>[];

    if (subjects.isEmpty) {
      return EventFormIslandRow(
        label: 'Fach',
        trailing: Text(
          subjectsAsync.isLoading ? 'Lädt …' : 'Keine Fächer',
          style: eventFormBodyStyle(
            context,
          ).copyWith(color: eventFormSecondaryLabel(context)),
        ),
      );
    }

    return EventFormMenuRow<String>(
      label: 'Fach',
      noneLabel: 'Kein Fach',
      options: [
        for (final subject in subjects)
          EventFormMenuOption(
            value: subject.id,
            label: subject.name,
            dotColor: subject.defaultColor,
          ),
      ],
      selected: _validSubjectId(subjects, state.subjectId),
      onSelected: (id) {
        onChanged(state.copyWith(subjectId: id, clearSubjectId: id == null));
      },
    );
  }

  String? _validSubjectId(List<CalendarSubject> subjects, String? subjectId) {
    if (subjectId != null && subjects.any((s) => s.id == subjectId)) {
      return subjectId;
    }
    return null;
  }
}
