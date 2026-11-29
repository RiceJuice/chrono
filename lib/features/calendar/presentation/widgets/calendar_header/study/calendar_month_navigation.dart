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
