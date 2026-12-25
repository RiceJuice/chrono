import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filter_text.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_settings_filter_widgets.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/material.dart';

import '../../../domain/calendar_event_form_state.dart';
import '../event_form_checklist_row.dart';
import '../event_form_island.dart';
import '../event_form_menu_row.dart';

/// Zuordnung des Termins (Chor, Stimmen, Schulzweig, Klasse) als iOS-Gruppe.
class EventAudienceSection extends StatelessWidget {
  const EventAudienceSection({
    super.key,
    required this.state,
    required this.onChanged,
    required this.classOptions,
    this.showRequiredHint = false,
  });

  final CalendarEventFormState state;
  final ValueChanged<CalendarEventFormState> onChanged;
  final List<String> classOptions;
  final bool showRequiredHint;

  static List<BackendChoir> get _choirOptions =>
      BackendChoir.values.where((v) => v != BackendChoir.unknown).toList();

  static List<BackendVoice> get _voiceOptions =>
      BackendVoice.values.where((v) => v != BackendVoice.unknown).toList();

  static List<BackendSchoolTrack> get _schoolTrackOptions => BackendSchoolTrack
      .values
      .where((v) => v != BackendSchoolTrack.unknown)
      .toList();

  static String _label<T>(T value, String Function(String) labelFor) {
    final backend = switch (value) {
      final BackendChoir v => v.toBackend(),
      final BackendVoice v => v.toBackend(),
      final BackendSchoolTrack v => v.toBackend(),
      _ => null,
    };
    return backend == null ? '$value' : labelFor(backend);
  }

  @override
  Widget build(BuildContext context) {
    final classSelected = normalizeCalendarFilterText(state.className);
    final classes = <String>{...classOptions, ?classSelected}.toList()..sort();
    final voices = _voiceOptions;

    return EventFormIsland(
      header: showRequiredHint ? 'Zuordnung (Pflicht)' : 'Zuordnung',
      footer: showRequiredHint
          ? 'Mindestens eine Zuordnung wählen. Nur passende Gruppen sehen '
                'den Termin.'
          : 'Nur passende Gruppen sehen diesen Termin.',
      children: [
        EventFormMenuRow<BackendChoir>(
          label: 'Chor',
          noneLabel: 'Keine',
          options: [
            for (final choir in _choirOptions)
              EventFormMenuOption(
                value: choir,
                label: _label(choir, calendarFilterChoirLabel),
              ),
          ],
          selected: state.choir == BackendChoir.unknown ? null : state.choir,
          onSelected: (choir) {
            onChanged(state.copyWith(choir: choir ?? BackendChoir.unknown));
          },
        ),
        if (state.additionalChoirsHint case final hint?)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.l,
              vertical: AppSpacing.m,
            ),
            child: Text(
              hint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        EventFormChecklistRow<BackendVoice>(
          label: 'Stimmen',
          emptyLabel: 'Keine',
          allLabel: 'Alle',
          options: [
            for (final voice in voices)
              EventFormMenuOption(
                value: voice,
                label: _label(voice, calendarFilterVoiceLabel),
              ),
          ],
          selected: state.voices.toSet(),
          onChanged: (selected) {
            onChanged(
              state.copyWith(
                voices: [
                  for (final voice in voices)
                    if (selected.contains(voice)) voice,
                ],
              ),
            );
          },
        ),
        EventFormMenuRow<BackendSchoolTrack>(
          label: 'Schulzweig',
          noneLabel: 'Keine',
          options: [
            for (final track in _schoolTrackOptions)
              EventFormMenuOption(
                value: track,
                label: _label(track, calendarFilterSchoolTrackLabel),
              ),
          ],
          selected: state.schoolTrack == BackendSchoolTrack.unknown
              ? null
              : state.schoolTrack,
          onSelected: (track) {
            onChanged(
              state.copyWith(schoolTrack: track ?? BackendSchoolTrack.unknown),
            );
          },
        ),
        EventFormMenuRow<String>(
          label: 'Klasse',
          noneLabel: 'Keine',
          options: [
            for (final className in classes)
              EventFormMenuOption(
                value: className,
                label: calendarFilterClassLabel(className),
              ),
          ],
          selected: classSelected,
          onSelected: (value) {
            onChanged(
              state.copyWith(className: value, clearClassName: value == null),
            );
          },
        ),
      ],
    );
  }
}
