import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/calendar_entry.dart';
import '../../../domain/calendar_event_form_state.dart';
import '../event_form_island.dart';
import 'event_form_text_field.dart';

/// Beschreibung und Notiz am Ende des Formulars (wie Notizen im Apple-Kalender).
class EventExtraSection extends StatelessWidget {
  const EventExtraSection({
    super.key,
    required this.state,
    required this.onChanged,
    required this.descriptionController,
    required this.noteController,
  });

  final CalendarEventFormState state;
  final ValueChanged<CalendarEventFormState> onChanged;
  final TextEditingController descriptionController;
  final TextEditingController noteController;

  @override
  Widget build(BuildContext context) {
    return EventFormIsland(
      header: 'Details',
      children: [
        if (state.type == CalendarEntryType.event)
          _TripSwitchRow(
            value: state.isTrip,
            onChanged: (value) => onChanged(state.copyWith(isTrip: value)),
          ),
        EventFormTextField(
          hint: 'Beschreibung',
          controller: descriptionController,
          minLines: 3,
          maxLines: 8,
          textInputAction: TextInputAction.newline,
        ),
        EventFormTextField(
          hint: 'Notiz',
          controller: noteController,
          minLines: 2,
          maxLines: 6,
          textInputAction: TextInputAction.newline,
        ),
      ],
    );
  }
}

/// Schalter „Konzert- oder Reisetermin“ (`is_trip`).
class _TripSwitchRow extends StatelessWidget {
  const _TripSwitchRow({required this.value, required this.onChanged});

  static const String _label = 'Konzert- oder Reisetermin';

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: _label,
      toggled: value,
      onTap: () => onChanged(!value),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.l,
            vertical: AppSpacing.s,
          ),
          child: Row(
            children: [
              Expanded(child: Text(_label, style: theme.textTheme.bodyLarge)),
              const SizedBox(width: AppSpacing.m),
              // Der Schalter selbst nimmt keine eigene Semantik auf; die ganze
              // Zeile ist das bedienbare Element.
              IgnorePointer(
                child: Switch.adaptive(value: value, onChanged: onChanged),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
