import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/calendar_entry.dart';
import '../../../domain/calendar_event_form_state.dart';
import '../chips/event_enum_chip_section.dart';
import '../event_form_island.dart';
import 'event_form_text_field.dart';

class EventExtraSection extends StatelessWidget {
  const EventExtraSection({
    super.key,
    required this.state,
    required this.onChanged,
    required this.noteController,
  });

  final CalendarEventFormState state;
  final ValueChanged<CalendarEventFormState> onChanged;
  final TextEditingController noteController;

  static List<String> get _dietOptions => BackendDiet.values
      .where((v) => v != BackendDiet.unknown)
      .map((v) => v.toBackend())
      .whereType<String>()
      .toList();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dietSelected = state.diet.toBackend();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.type == CalendarEntryType.event) ...[
          EventFormIsland(
            children: [
              _TripSwitchRow(
                value: state.isTrip,
                onChanged: (value) => onChanged(state.copyWith(isTrip: value)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
        ],
        EventFormIsland(
          children: [
            EventFormTextField(
              hint: 'Notiz',
              controller: noteController,
              maxLines: 2,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.m),
        EventSingleSelectChipSection(
          title: 'Ernährung',
          options: _dietOptions,
          labelFor: (value) {
            final diet = BackendDietCodec.fromBackend(value);
            return diet.displayLabel;
          },
          selectedValue: dietSelected,
          selectedColor: scheme.primary,
          chipBackgroundColor: scheme.surfaceContainerHighest,
          onSelected: (value) {
            final diet = value == null
                ? BackendDiet.unknown
                : BackendDietCodec.fromBackend(value);
            onChanged(state.copyWith(diet: diet));
          },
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
