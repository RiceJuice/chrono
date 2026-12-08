import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:flutter/cupertino.dart';
import 'package:rrule/rrule.dart';

import '../../../domain/calendar_event_form_state.dart';
import '../event_form_checklist_row.dart';
import '../event_form_island.dart';
import '../event_form_island_row.dart';
import '../event_form_menu_row.dart';
import '../pickers/event_date_time_pickers.dart';
import '../pickers/event_inline_date_picker.dart';
import '../pickers/event_picker_pill.dart';

enum _RecurrenceField { seriesStart, seriesEnd }

class EventRecurrenceSection extends StatefulWidget {
  const EventRecurrenceSection({
    super.key,
    required this.state,
    required this.onChanged,
  });

  final CalendarEventFormState state;
  final ValueChanged<CalendarEventFormState> onChanged;

  @override
  State<EventRecurrenceSection> createState() => _EventRecurrenceSectionState();
}

class _EventRecurrenceSectionState extends State<EventRecurrenceSection> {
  static const _expandDuration = Duration(milliseconds: 280);
  static const _expandCurve = Curves.easeInOutCubic;

  _RecurrenceField? _activeField;

  void _toggleField(_RecurrenceField field) {
    final opening = _activeField != field;
    AppHaptics.expandToggle(opening: opening);
    setState(() {
      _activeField = opening ? field : null;
    });
  }

  bool _isActive(_RecurrenceField field) => _activeField == field;

  @override
  Widget build(BuildContext context) {
    final series = widget.state.seriesEdit;
    if (series == null) return const SizedBox.shrink();

    return EventFormIsland(
      header: 'Wiederholung',
      children: [
        EventFormMenuRow<Frequency>(
          label: 'Wiederholen',
          options: const [
            EventFormMenuOption(value: Frequency.daily, label: 'Täglich'),
            EventFormMenuOption(value: Frequency.weekly, label: 'Wöchentlich'),
            EventFormMenuOption(value: Frequency.monthly, label: 'Monatlich'),
          ],
          selected: series.frequency,
          onSelected: (freq) {
            if (freq == null) return;
            widget.onChanged(
              widget.state.copyWith(
                seriesEdit: series.copyWith(frequency: freq),
              ),
            );
          },
        ),
        if (series.frequency == Frequency.weekly)
          EventFormChecklistRow<int>(
            label: 'Wochentage',
            options: [
              for (final day in _WeekdayLabels.weekdayOrder)
                EventFormMenuOption(
                  value: day,
                  label: _WeekdayLabels.labels[day]!,
                ),
            ],
            selected: series.weekdays,
            requireOne: true,
            emptyLabel: 'Auswählen',
            allLabel: 'Jeden Tag',
            summaryFor: (chosen) => _WeekdayLabels.formatSelection({
              for (final option in chosen) option.value,
            }),
            onChanged: (days) {
              widget.onChanged(
                widget.state.copyWith(
                  seriesEdit: series.copyWith(weekdays: days),
                ),
              );
            },
          ),
        _ExpandableRecurrenceBlock(
          row: EventFormIslandRow(
            label: 'Beginn',
            trailing: EventPickerPill(
              label: EventDateTimePickers.formatDateShort(series.seriesStart),
              isActive: _isActive(_RecurrenceField.seriesStart),
              onTap: () => _toggleField(_RecurrenceField.seriesStart),
            ),
          ),
          expandedChild: _isActive(_RecurrenceField.seriesStart)
              ? EventInlineDatePicker(
                  value: series.seriesStart,
                  onChanged: (day) {
                    widget.onChanged(
                      widget.state.copyWith(
                        seriesEdit: series.copyWith(seriesStart: day),
                      ),
                    );
                  },
                )
              : null,
        ),
        _ExpandableRecurrenceBlock(
          row: EventFormIslandRow(
            label: 'Ende',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (series.seriesEnd != null)
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(36, 36),
                    onPressed: () {
                      AppHaptics.selection();
                      setState(() => _activeField = null);
                      widget.onChanged(
                        widget.state.copyWith(
                          seriesEdit: series.copyWith(clearSeriesEnd: true),
                        ),
                      );
                    },
                    child: Icon(
                      CupertinoIcons.xmark_circle_fill,
                      size: 20,
                      semanticLabel: 'Serienende entfernen',
                      color: CupertinoColors.tertiaryLabel.resolveFrom(context),
                    ),
                  ),
                EventPickerPill(
                  label: series.seriesEnd == null
                      ? 'Nie'
                      : EventDateTimePickers.formatDateShort(series.seriesEnd!),
                  isActive: _isActive(_RecurrenceField.seriesEnd),
                  onTap: () => _toggleField(_RecurrenceField.seriesEnd),
                ),
              ],
            ),
          ),
          expandedChild: _isActive(_RecurrenceField.seriesEnd)
              ? EventInlineDatePicker(
                  value: series.seriesEnd ?? AppDateTime.todayLocal(),
                  onChanged: (day) {
                    widget.onChanged(
                      widget.state.copyWith(
                        seriesEdit: series.copyWith(seriesEnd: day),
                      ),
                    );
                  },
                )
              : null,
        ),
      ],
    );
  }
}

class _ExpandableRecurrenceBlock extends StatelessWidget {
  const _ExpandableRecurrenceBlock({
    required this.row,
    required this.expandedChild,
  });

  final EventFormIslandRow row;
  final Widget? expandedChild;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        AnimatedSize(
          duration: _EventRecurrenceSectionState._expandDuration,
          curve: _EventRecurrenceSectionState._expandCurve,
          alignment: Alignment.topCenter,
          child: expandedChild ?? const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _WeekdayLabels {
  _WeekdayLabels._();

  static const weekdayOrder = <int>[
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
    DateTime.saturday,
    DateTime.sunday,
  ];

  static const labels = <int, String>{
    DateTime.monday: 'Montag',
    DateTime.tuesday: 'Dienstag',
    DateTime.wednesday: 'Mittwoch',
    DateTime.thursday: 'Donnerstag',
    DateTime.friday: 'Freitag',
    DateTime.saturday: 'Samstag',
    DateTime.sunday: 'Sonntag',
  };

  static const shortLabels = <int, String>{
    DateTime.monday: 'Mo',
    DateTime.tuesday: 'Di',
    DateTime.wednesday: 'Mi',
    DateTime.thursday: 'Do',
    DateTime.friday: 'Fr',
    DateTime.saturday: 'Sa',
    DateTime.sunday: 'So',
  };

  static String formatSelection(Set<int> weekdays) {
    if (weekdays.isEmpty) return 'Auswählen';
    final sorted = weekdays.toList()..sort();
    if (sorted.length == 1) return labels[sorted.first]!;
    return sorted.map((d) => shortLabels[d]!).join(', ');
  }
}
