import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_subject.dart';
import 'package:chronoapp/features/exams/domain/exam_lesson_replacement.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_schedule_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 15);
  DateTime at(int h, int m) => DateTime(day.year, day.month, day.day, h, m);

  CalendarEntry lesson(
    String id,
    String subject,
    DateTime start, {
    CalendarEntryType type = CalendarEntryType.lesson,
  }) => CalendarEntry(
    id: id,
    eventName: subject == 'math' ? 'Mathematik' : 'Physik',
    location: '1.01',
    startTime: start,
    endTime: start.add(const Duration(minutes: 45)),
    accentColor: Colors.blue,
    type: type,
    subjectId: subject,
  );

  SchoolAssessment exam(String subject, DateTime start, int minutes) =>
      SchoolAssessment(
        id: 'e1',
        profileId: 'p',
        kind: SchoolAssessmentKind.schulaufgabe,
        subjectId: subject,
        scheduledAt: start,
        endedAt: start.add(Duration(minutes: minutes)),
        scheduleSource: SchoolAssessmentScheduleSource.customDate,
        createdAt: day,
      );

  const subjects = {
    'math': CalendarSubject(
      id: 'math',
      name: 'Mathematik',
      defaultColor: Colors.blue,
    ),
  };

  final entries = [
    lesson('a', 'math', at(8, 0)),
    lesson('b', 'physics', at(8, 45)),
    lesson('c', 'math', at(9, 30)),
    lesson('d', 'physics', at(9, 30), type: CalendarEntryType.event),
  ];

  test('two-hour exam replaces both covered lessons with one entry', () {
    final result = replaceLessonsCoveredByExams(
      entries: entries,
      exams: [exam('math', at(8, 0), 90)],
      subjectsById: subjects,
    );
    expect(result.map((e) => e.id), ['exam:e1', 'c', 'd']);
    final replacement = result.first;
    expect(replacement.startTime, at(8, 0));
    expect(replacement.endTime, at(9, 30));
    expect(replacement.subjectId, 'math');
    expect(replacement.eventName, 'Mathematik');
    expect(replacement.location, '1.01');
    expect(replacement.type, CalendarEntryType.lesson);
  });

  test('takes the exam subject when only other lessons are covered', () {
    final result = replaceLessonsCoveredByExams(
      entries: entries,
      exams: [exam('math', at(8, 45), 45)],
      subjectsById: subjects,
    );
    expect(result.map((e) => e.id), ['a', 'exam:e1', 'c', 'd']);
    expect(result[1].eventName, 'Mathematik');
    expect(result[1].subjectId, 'math');
  });

  test('leaves the day untouched when no lesson is covered', () {
    final result = replaceLessonsCoveredByExams(
      entries: entries,
      exams: [exam('math', at(14, 0), 45)],
      subjectsById: subjects,
    );
    expect(identical(result, entries), isTrue);
  });
}
