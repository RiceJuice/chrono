import 'package:chronoapp/core/time/app_date_time.dart';

import '../../../../domain/calendar_entry_span.dart';
import '../../../../domain/models/calendar_entry.dart';

class CalendarEntryTemporalState {
  const CalendarEntryTemporalState({
    required this.isPast,
    required this.isToday,
  });

  final bool isPast;
  final bool isToday;

  static CalendarEntryTemporalState fromEntry(
    CalendarEntry entry, {
    DateTime? now,
  }) {
    final span = calendarEntrySpan(entry);
    if (entry.type != CalendarEntryType.breakType && span.isMultiDay) {
      return CalendarEntryTemporalState(
        isPast: AppDateTime.isPastInstant(span.end, now: now),
        isToday: span.coversDay(now ?? DateTime.now()),
      );
    }
    return CalendarEntryTemporalState(
      isPast: AppDateTime.isPastInstant(entry.endTime, now: now),
      isToday: AppDateTime.isTodayLocal(entry.startTime, now: now),
    );
  }
}
