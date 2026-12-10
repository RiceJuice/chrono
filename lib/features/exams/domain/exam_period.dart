import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';

typedef ExamPeriod = ({DateTime start, DateTime end});

/// A custom lesson length is retained exactly; presets use whole 45-minute units.
int examSchoolHours(ExamPeriod period) {
  final duration = period.end.difference(period.start);
  const unit = Duration(minutes: 45);
  if (duration.inMicroseconds % unit.inMicroseconds != 0) return 0;
  final hours = duration.inMicroseconds ~/ unit.inMicroseconds;
  return hours >= 1 && hours <= 8 ? hours : 0;
}

ExamPeriod examPeriodForSchoolHours(DateTime start, int hours) {
  if (hours < 1 || hours > 8) throw ArgumentError.value(hours, 'hours');
  return (start: start, end: start.add(Duration(minutes: 45 * hours)));
}

ExamPeriod suggestExamPeriod({
  required List<CalendarEntry> entries,
  required String? subjectId,
  required ExamPeriod current,
  DateTime? day,
  DateTime? now,
}) {
  final candidates =
      entries
          .where(
            (entry) =>
                subjectId != null &&
                subjectId.isNotEmpty &&
                entry.type == CalendarEntryType.lesson &&
                entry.subjectId == subjectId &&
                (day == null
                    ? entry.endTime.isAfter(now ?? DateTime.now())
                    : entry.startTime.year == day.year &&
                          entry.startTime.month == day.month &&
                          entry.startTime.day == day.day),
          )
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
  if (candidates.isNotEmpty) {
    final lesson = candidates.first;
    return (start: lesson.startTime, end: lesson.endTime);
  }
  if (day == null) return current;
  final start = DateTime(
    day.year,
    day.month,
    day.day,
    current.start.hour,
    current.start.minute,
  );
  return (start: start, end: start.add(current.end.difference(current.start)));
}
