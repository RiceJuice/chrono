import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/exams/domain/exam_period.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 14);
  final start = DateTime(2026, 12, 14, 8);
  final current = (start: start, end: start.add(const Duration(minutes: 90)));
  CalendarEntry lesson(String subject, int minute, {DateTime? on}) =>
      CalendarEntry(
        id: subject,
        eventName: subject,
        subjectId: subject,
        startTime: on ?? start,
        endTime: (on ?? start).add(Duration(minutes: minute)),
        accentColor: Colors.blue,
        type: CalendarEntryType.lesson,
      );

  test(
    'keeps the exact calendar lesson length, including nonstandard durations',
    () {
      final result = suggestExamPeriod(
        entries: [lesson('math', 40)],
        subjectId: 'math',
        current: current,
        day: day,
      );
      expect(result.end.difference(result.start), const Duration(minutes: 40));
      expect(examSchoolHours(result), 0);
    },
  );
  test('only uses the selected subject on the chosen date', () {
    final result = suggestExamPeriod(
      entries: [
        lesson('german', 45),
        lesson('math', 60, on: DateTime(2026, 12, 15, 9)),
      ],
      subjectId: 'math',
      current: current,
      day: day,
    );
    expect(result, current);
  });
  test(
    'moving to a day without a lesson retains custom clock time and duration',
    () {
      final result = suggestExamPeriod(
        entries: [],
        subjectId: 'math',
        current: current,
        day: DateTime(2026, 12, 20),
      );
      expect(result.start, DateTime(2026, 12, 20, 8));
      expect(result.end, DateTime(2026, 12, 20, 9, 30));
    },
  );
  test('initial suggestion includes the lesson currently taking place', () {
    final result = suggestExamPeriod(
      entries: [lesson('math', 45)],
      subjectId: 'math',
      current: current,
      now: start.add(const Duration(minutes: 20)),
    );
    expect(result.end, start.add(const Duration(minutes: 45)));
  });
  test('school hour presets are 45 minutes and custom times remain custom', () {
    expect(
      examPeriodForSchoolHours(start, 2).end,
      DateTime(2026, 12, 14, 9, 30),
    );
    expect(examSchoolHours(examPeriodForSchoolHours(start, 3)), 3);
    expect(
      examSchoolHours((
        start: start,
        end: start.add(const Duration(minutes: 44, seconds: 59)),
      )),
      0,
    );
    expect(() => examPeriodForSchoolHours(start, 0), throwsArgumentError);
  });
}
