import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_navigation.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_viewport.dart';
import '../../providers/calendar_providers.dart';
import '../../theme/calendar_presentation_theme.dart';
import 'calendar_break_range_bar.dart';
import 'calendar_day_cell.dart';
import 'calendar_day_markers.dart';
import 'calendar_header_entry_range.dart';
import 'calendar_day_spring_interaction.dart';
import 'study/calendar_swipe_hint.dart';
import 'week_timetable_mobile_day_header.dart';
import '../calendar_week_layout_tokens.dart';

const _calendarMorphDuration = Duration(milliseconds: 420);
const _calendarMorphCurve = Cubic(0.2, 0.8, 0.2, 1);

class CustomTableCalendar extends ConsumerStatefulWidget {
  const CustomTableCalendar({
    super.key,
    required this.calendarFormat,
    required this.onFormatChanged,
    this.weekTimetableMode = false,
    this.leftGutterWidth = 0,
  });

  final CalendarFormat calendarFormat;
  final ValueChanged<CalendarFormat> onFormatChanged;
  final bool weekTimetableMode;
  final double leftGutterWidth;

  @override
  ConsumerState<CustomTableCalendar> createState() =>
      _CustomTableCalendarState();
}

class _CustomTableCalendarState extends ConsumerState<CustomTableCalendar> {
  DateTime? _pendingProgrammaticFocusedDay;
  bool _skipInitialPageChanged = true;
  final _swipeHintLink = CalendarSwipeHintLink();

  bool _isSameMonth(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month;
  }

  bool get _dayInteractionEnabled => !widget.weekTimetableMode;

  /// Tages-Snap (Phone-Portrait): runde Auswahlbox.
  /// Wochen-Snap (Landscape/Tablet): nur normale Zellen.
  bool _showSelectedDayIndicator(BuildContext context) {
    if (!widget.weekTimetableMode) return true;
    return weekSchedulePanStrideFor(context) == WeekSchedulePanStride.day;
  }

  Widget _wrapDayInteraction(Widget child) {
    return CalendarDaySpringInteraction(
      enabled: _dayInteractionEnabled,
      child: child,
    );
  }

  DateTime _selectedDayForPage(
    DateTime focusedDay,
    DateTime currentSelectedDay,
  ) {
    final normalizedFocusedDay = DateTime(
      focusedDay.year,
      focusedDay.month,
      focusedDay.day,
    );

    switch (widget.calendarFormat) {
      case CalendarFormat.month:
        final today = AppDateTime.todayLocal();
        if (today.year == normalizedFocusedDay.year &&
            today.month == normalizedFocusedDay.month) {
          return today;
        }
        return DateTime(
          normalizedFocusedDay.year,
          normalizedFocusedDay.month,
          1,
        );
      case CalendarFormat.week:
        return AppDateTime.sameWeekdayInWeekOf(
          weekReference: normalizedFocusedDay,
          weekdaySource: currentSelectedDay,
        );
      case CalendarFormat.twoWeeks:
        return normalizedFocusedDay;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.weekTimetableMode) {
      return AnimatedPadding(
        duration: _calendarMorphDuration,
        curve: _calendarMorphCurve,
        padding: EdgeInsets.only(left: widget.leftGutterWidth),
        child: WeekTimetableMobileDayHeader(
          showSelectedDayIndicator: _showSelectedDayIndicator(context),
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final selectedDay = ref.watch(selectedDayProvider);
    final focusedDay = ref.watch(focusedDayProvider);
    final showSelectedDayIndicator = _showSelectedDayIndicator(context);
    final headerRange = calendarHeaderEntryRange(
      focusedDay: focusedDay,
      calendarFormat: widget.calendarFormat,
    );
    final dayMarkersByDate = ref
        .watch(filteredCalendarEntriesInLocalRangeProvider(headerRange))
        .maybeWhen(
          data: buildCalendarDayMarkers,
          orElse: () => const <DateTime, CalendarDayMarkerData>{},
        );
    final breakRangeByDate = ref
        .watch(calendarBreakDaysInLocalRangeProvider(headerRange))
        .maybeWhen(
          data: buildBreakRangeSegmentsFromDays,
          orElse: () => const <DateTime, CalendarBreakRangeSegment>{},
        );
    final holidayDays = ref
        .watch(calendarHolidayDaysInLocalRangeProvider(headerRange))
        .maybeWhen(
          data: (days) => days.map(normalizeCalendarDay).toSet(),
          orElse: () => const <DateTime>{},
        );
    // Dot colour rule: as soon as the user has more than one choir active
    // in the calendar filter, choir- *and* event-type segments are tinted
    // by their associated choir so the user can tell different choirs
    // apart at a glance. With a single (or no) choir selected, the plain
    // per-type colours are used.
    final activeChoirCount = ref.watch(
      calendarFiltersProvider.select((filters) => filters.choirs.length),
    );
    final markerColorResolver = CalendarMarkerColorResolver.standard(
      distinguishChoirs: activeChoirCount > 1,
      palette: CalendarMarkerColorPalette.standard.copyWith(
        byType: <CalendarEntryType, Color>{
          ...CalendarMarkerColorPalette.standard.byType,
          CalendarEntryType.breakType: CalendarPresentationTheme.holidayBlue(
            context,
          ),
        },
      ),
    );
    final vacationRangeColor = CalendarPresentationTheme.vacationRangeBarColor(
      context,
    );

    // Tage des Nachbarmonats im Monatsraster bleiben ohne Markierung; die
    // Linie eines mehrtägigen Termins endet dort am Zellrand.
    bool isOutsideVisibleMonth(DateTime day, DateTime pageFocusedDay) {
      return widget.calendarFormat == CalendarFormat.month &&
          !_isSameMonth(day, pageFocusedDay);
    }

    CalendarBreakRangeSegment? breakSegmentFor(DateTime day) {
      return breakRangeByDate[normalizeCalendarDay(day)];
    }

    Widget wrapWithVacationShell({
      required DateTime day,
      required Widget child,
      CalendarDayMarkerData? marker,
    }) {
      return CalendarDayVacationShell(
        breakRangeSegment: breakSegmentFor(day),
        breakRangeColor: vacationRangeColor,
        multiDayMarker: marker?.multiDay,
        markerColorResolver: markerColorResolver,
        child: child,
      );
    }

    ref.listen<DateTime>(selectedDayProvider, (previous, next) {
      if (widget.weekTimetableMode) return;
      final currentFocusedDay = ref.read(focusedDayProvider);
      if (!isSameDay(currentFocusedDay, next)) {
        _pendingProgrammaticFocusedDay = AppDateTime.localDay(next);
        ref.read(focusedDayProvider.notifier).update(next);
      }
    });

    final table = TableCalendar(
      onCalendarCreated: _swipeHintLink.attach,
      locale: 'de_DE',
      startingDayOfWeek: StartingDayOfWeek.monday,
      firstDay: kCalendarTableFirstDay,
      lastDay: kCalendarTableLastDay,
      // Studienversion R00b: Heute-Markierung nach der zentralen Uhr.
      currentDay: AppDateTime.todayLocal(),
      calendarFormat: widget.calendarFormat,
      focusedDay: focusedDay,
      pageJumpingEnabled: true,
      pageAnimationEnabled: !widget.weekTimetableMode,
      eventLoader: (day) {
        final marker = dayMarkersByDate[normalizeCalendarDay(day)];
        if (marker == null) return const [];
        return <CalendarDayMarkerData>[marker];
      },
      rowHeight: kCalendarDayRowHeight,
      daysOfWeekHeight: kCalendarDaysOfWeekHeight,
      availableGestures: widget.weekTimetableMode
          ? AvailableGestures.none
          : AvailableGestures.horizontalSwipe,
      headerVisible: false,
      calendarStyle: CalendarStyle(
        cellMargin: const EdgeInsets.all(kCalendarDayCellMargin),
        selectedDecoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
        selectedTextStyle: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        todayDecoration: const BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
        ),
        todayTextStyle: TextStyle(
          color: CalendarPresentationTheme.todayAccentColor(context),
          fontWeight: FontWeight.w700,
        ),
        weekendTextStyle: TextStyle(color: scheme.onSurface),
        outsideTextStyle: TextStyle(
          color: scheme.onSurface.withValues(alpha: 0.3),
        ),
      ),
      headerStyle: const HeaderStyle(
        formatButtonVisible: false,
        titleCentered: false,
        leftChevronVisible: false,
        rightChevronVisible: false,
      ),
      calendarBuilders: CalendarBuilders(
        // Punkte und Linie zeichnen die Tageszellen selbst. Hier steht nur
        // die Ansage des mehrtägigen Termins: TableCalendar ersetzt die
        // Semantik der Zelle durch das Datum.
        markerBuilder: (context, day, events) {
          final marker = events.isEmpty ? null : events.first;
          final multiDay = marker is CalendarDayMarkerData
              ? marker.multiDay
              : null;
          if (multiDay == null || isOutsideVisibleMonth(day, focusedDay)) {
            return const SizedBox.shrink();
          }
          return Positioned.fill(
            child: Semantics(
              label: multiDay.semanticsLabel,
              child: const SizedBox.expand(),
            ),
          );
        },
        defaultBuilder: (context, day, focusedDay) {
          final marker = dayMarkersByDate[normalizeCalendarDay(day)];
          final normalizedDay = normalizeCalendarDay(day);
          final isHoliday = holidayDays.contains(normalizedDay);
          return _wrapDayInteraction(
            wrapWithVacationShell(
              day: day,
              marker: marker,
              child: CalendarDayNumberCell(
                day: day,
                marker: marker,
                colorResolver: markerColorResolver,
                dayNumberColor: isHoliday
                    ? CalendarPresentationTheme.holidayBlue(context)
                    : null,
                isToday: false,
              ),
            ),
          );
        },
        outsideBuilder: (context, day, focusedDay) {
          return _wrapDayInteraction(
            wrapWithVacationShell(
              day: day,
              child: CalendarDayNumberCell(
                day: day,
                marker: null,
                colorResolver: markerColorResolver,
                dayNumberColor: scheme.onSurface.withValues(alpha: 0.3),
                isToday: false,
              ),
            ),
          );
        },
        selectedBuilder: (context, day, focusedDay) {
          if (!showSelectedDayIndicator) {
            return null;
          }
          if (widget.calendarFormat == CalendarFormat.month &&
              !_isSameMonth(day, focusedDay)) {
            return _wrapDayInteraction(
              wrapWithVacationShell(
                day: day,
                child: Container(
                  margin: const EdgeInsets.all(2),
                  alignment: Alignment.center,
                  child: Text(
                    '${day.day}',
                    style: TextStyle(
                      color: scheme.onSurface.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ),
            );
          }

          final marker = dayMarkersByDate[normalizeCalendarDay(day)];
          final normalizedDay = normalizeCalendarDay(day);
          final isHoliday = holidayDays.contains(normalizedDay);

          return _wrapDayInteraction(
            wrapWithVacationShell(
              day: day,
              marker: marker,
              child: CalendarDaySelectionAppear(
                day: day,
                child: CalendarSelectedDayCell(
                  day: day,
                  marker: marker,
                  colorResolver: markerColorResolver,
                  dayNumberColor: isHoliday
                      ? CalendarPresentationTheme.holidayBlue(context)
                      : null,
                ),
              ),
            ),
          );
        },
        todayBuilder: (context, day, focusedDay) {
          if (isSameDay(day, selectedDay) && showSelectedDayIndicator) {
            return null;
          }
          final marker = isOutsideVisibleMonth(day, focusedDay)
              ? null
              : dayMarkersByDate[normalizeCalendarDay(day)];
          final normalizedDay = normalizeCalendarDay(day);
          final isHoliday = holidayDays.contains(normalizedDay);
          return _wrapDayInteraction(
            wrapWithVacationShell(
              day: day,
              marker: marker,
              child: CalendarDayNumberCell(
                day: day,
                marker: marker,
                colorResolver: markerColorResolver,
                dayNumberColor: isHoliday
                    ? CalendarPresentationTheme.holidayBlue(context)
                    : null,
                isToday: !isHoliday,
              ),
            ),
          );
        },
      ),
      selectedDayPredicate: showSelectedDayIndicator
          ? (day) => isSameDay(selectedDay, day)
          : (_) => false,
      onFormatChanged: widget.onFormatChanged,
      onDaySelected: (newSelectedDay, newFocusedDay) {
        if (widget.weekTimetableMode) return;
        final currentSelectedDay = ref.read(selectedDayProvider);
        if (isSameDay(currentSelectedDay, newSelectedDay)) return;
        ref
            .read(selectedDayProvider.notifier)
            .update(newSelectedDay, origin: CalendarDaySelectionOrigin.tap);
        ref.read(focusedDayProvider.notifier).update(newFocusedDay);
      },
      onPageChanged: (newFocusedDay) {
        if (_skipInitialPageChanged) {
          _skipInitialPageChanged = false;
          return;
        }
        final pendingProgrammaticFocusedDay = _pendingProgrammaticFocusedDay;
        if (widget.weekTimetableMode) {
          if (pendingProgrammaticFocusedDay != null &&
              isSameDay(
                pendingProgrammaticFocusedDay,
                AppDateTime.localDay(newFocusedDay),
              )) {
            _pendingProgrammaticFocusedDay = null;
            ref
                .read(focusedDayProvider.notifier)
                .update(pendingProgrammaticFocusedDay);
            return;
          }
          _pendingProgrammaticFocusedDay = null;
          ref
              .read(focusedDayProvider.notifier)
              .update(AppDateTime.localDay(newFocusedDay));
          return;
        }
        final isProgrammaticMonthJump =
            pendingProgrammaticFocusedDay != null &&
            widget.calendarFormat == CalendarFormat.month &&
            _isSameMonth(pendingProgrammaticFocusedDay, newFocusedDay);
        if (isProgrammaticMonthJump ||
            (pendingProgrammaticFocusedDay != null &&
                isSameDay(pendingProgrammaticFocusedDay, newFocusedDay))) {
          _pendingProgrammaticFocusedDay = null;
          ref
              .read(focusedDayProvider.notifier)
              .update(pendingProgrammaticFocusedDay);
          return;
        }
        _pendingProgrammaticFocusedDay = null;
        final currentSelectedDay = ref.read(selectedDayProvider);
        final nextSelectedDay = _selectedDayForPage(
          newFocusedDay,
          currentSelectedDay,
        );
        ref.read(selectedDayProvider.notifier).update(nextSelectedDay);
        ref.read(focusedDayProvider.notifier).update(nextSelectedDay);
      },
    );

    return AnimatedPadding(
      duration: _calendarMorphDuration,
      curve: _calendarMorphCurve,
      padding: EdgeInsets.only(left: widget.leftGutterWidth),
      // Studienversion: einmaliger Wisch-Hinweis für die Leiste.
      child: CalendarSwipeHint(link: _swipeHintLink, child: table),
    );
  }
}
