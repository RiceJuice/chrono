import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_navigation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Studienmodus R01a-A: Ist das Monatsmenü am Titel offen?
class CalendarMonthPickerOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void set({required bool isOpen}) => state = isOpen;
}

final calendarMonthPickerOpenProvider =
    NotifierProvider<CalendarMonthPickerOpen, bool>(
      CalendarMonthPickerOpen.new,
    );

/// Erster und letzter Monat, den der Kalender anzeigen kann.
DateTime get calendarFirstMonth =>
    DateTime(kCalendarTableFirstDay.year, kCalendarTableFirstDay.month);
DateTime get calendarLastMonth =>
    DateTime(kCalendarTableLastDay.year, kCalendarTableLastDay.month);

bool isCalendarMonthInRange(DateTime month) {
  final m = DateTime(month.year, month.month);
  return !m.isBefore(calendarFirstMonth) && !m.isAfter(calendarLastMonth);
}

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// Gleicher Tag im Zielmonat, an die Monatslänge angepasst (31. → 30.).
DateTime dayInMonthKeepingDay(DateTime source, int year, int month) {
  final day = source.day.clamp(1, daysInMonth(year, month));
  return DateTime(year, month, day);
}

/// Begrenzt [day] auf den darstellbaren Kalenderbereich.
DateTime clampToCalendarRange(DateTime day) {
  if (day.isBefore(kCalendarTableFirstDay)) {
    return AppDateTime.localDay(kCalendarTableFirstDay);
  }
  if (day.isAfter(kCalendarTableLastDay)) {
    return AppDateTime.localDay(kCalendarTableLastDay);
  }
  return day;
}

/// Wählt [day]; der Kalender springt über den bestehenden Listener in
/// `CustomTableCalendar` (setzt auch `focusedDayProvider`) dorthin.
void selectCalendarDay(WidgetRef ref, DateTime day) {
  ref.read(selectedDayProvider.notifier).update(clampToCalendarRange(day));
}

/// ISO-Kalenderwoche (wie im Kalenderheader).
int isoWeekNumber(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
  final firstThursday = DateTime(thursday.year, 1, 4);
  final weekOneThursday = firstThursday.add(
    Duration(days: DateTime.thursday - firstThursday.weekday),
  );
  return 1 + thursday.difference(weekOneThursday).inDays ~/ 7;
}

/// Fortlaufender Index des Monats bzw. der Woche von [day] (für Abstände).
int calendarPageIndex(DateTime day, {required bool weekFormat}) {
  if (weekFormat) {
    final monday = AppDateTime.localMondayOfWeek(day);
    return AppDateTime.localCalendarDaysBetween(kCalendarTableFirstDay, monday) ~/
        7;
  }
  return day.year * 12 + day.month - 1;
}

/// Erster Tag (Monat) bzw. Montag (Woche) [offset] Seiten nach [focusedDay].
DateTime calendarPageStart(
  DateTime focusedDay, {
  required bool weekFormat,
  required int offset,
}) {
  if (weekFormat) {
    return AppDateTime.addLocalCalendarDays(
      AppDateTime.localMondayOfWeek(focusedDay),
      offset * 7,
    );
  }
  return DateTime(focusedDay.year, focusedDay.month + offset);
}

/// Liegt die Seite [offset] noch im Kalenderbereich?
bool isCalendarPageInRange(
  DateTime focusedDay, {
  required bool weekFormat,
  required int offset,
}) {
  final start = calendarPageStart(
    focusedDay,
    weekFormat: weekFormat,
    offset: offset,
  );
  if (!weekFormat) return isCalendarMonthInRange(start);
  final end = AppDateTime.addLocalCalendarDays(start, 6);
  return !end.isBefore(kCalendarTableFirstDay) &&
      !start.isAfter(kCalendarTableLastDay);
}

/// Tag, der beim Wechsel um [offset] Seiten gewählt wird – wie beim Wischen
/// im Raster: Monat → heute (falls im Zielmonat) sonst der 1.; Woche →
/// gleicher Wochentag wie der gewählte Tag.
DateTime calendarSwipeTargetDay({
  required DateTime focusedDay,
  required DateTime selectedDay,
  required bool weekFormat,
  required int offset,
  DateTime? today,
}) {
  final start = calendarPageStart(
    focusedDay,
    weekFormat: weekFormat,
    offset: offset,
  );
  if (weekFormat) {
    return AppDateTime.sameWeekdayInWeekOf(
      weekReference: start,
      weekdaySource: selectedDay,
    );
  }
  final now = today ?? AppDateTime.todayLocal();
  if (now.year == start.year && now.month == start.month) return now;
  return start;
}
