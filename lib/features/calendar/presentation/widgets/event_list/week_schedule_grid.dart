import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_all_day_break_layout.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_day_columns.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_layout.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_timeline.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WeekScheduleGrid extends ConsumerWidget {
  const WeekScheduleGrid({
    required this.monday,
    this.showTimelineColumn = true,
    this.hourHeight,
    this.allDaySectionHeight,
    this.scrollPadding = EdgeInsets.zero,
    super.key,
  });

  final DateTime monday;
  final bool showTimelineColumn;
  final double? hourHeight;
  final double? allDaySectionHeight;
  final EdgeInsets scrollPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolvedHourHeight =
        hourHeight ?? weekScheduleHourHeightFor(context);
    final weekDays = List<DateTime>.generate(
      7,
      (index) => AppDateTime.addLocalCalendarDays(monday, index),
    );
    final asyncDays = weekDays
        .map((day) => ref.watch(filteredCalendarEntriesForDayProvider(day)))
        .toList(growable: false);

    for (final asyncDay in asyncDays) {
      if (asyncDay.hasError) {
        return Center(child: Text('Fehler: ${asyncDay.error}'));
      }
    }
    for (final asyncDay in asyncDays) {
      if (!asyncDay.hasValue) {
        return const Center(child: CircularProgressIndicator());
      }
    }

    final entriesByDay = asyncDays
        .map((asyncDay) => asyncDay.value ?? const <CalendarEntry>[])
        .toList(growable: false);
    final regularEntriesByDay = entriesByDay
        .map(
          (entries) => entries
              .where((entry) => entry.type != CalendarEntryType.breakType)
              .toList(growable: false),
        )
        .toList(growable: false);
    final bounds = computeWeekScheduleBoundsOrDefault(
      regularEntriesByDay,
      days: weekDays,
    );

    final totalHeight = bounds.heightForHourHeight(resolvedHourHeight);

    final resolvedAllDayHeight = allDaySectionHeight ??
        weekAllDaySectionHeight(
          layoutWeekAllDayBreaks(entriesByDay: entriesByDay).laneCount,
        );

    return Column(
      children: [
        WeekAllDayBreakRow(
          weekDays: weekDays,
          entriesByDay: entriesByDay,
          showTimelineColumn: showTimelineColumn,
          sectionHeight: resolvedAllDayHeight,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: scrollPadding,
            child: SizedBox(
              height: totalHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showTimelineColumn)
                    WeekTimelineColumn(
                      bounds: bounds,
                      totalHeight: totalHeight,
                      hourHeight: resolvedHourHeight,
                    ),
                  Expanded(
                    child: WeekDayColumns(
                      weekDays: weekDays,
                      entriesByDay: entriesByDay,
                      bounds: bounds,
                      totalHeight: totalHeight,
                      hourHeight: resolvedHourHeight,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
