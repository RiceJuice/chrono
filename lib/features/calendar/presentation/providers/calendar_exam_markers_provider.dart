import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_marker_pill.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

final calendarExamMarkersProvider = Provider<List<CalendarExamMarker>>((ref) {
  final exams = ref.watch(schoolAssessmentsProvider).asData?.value ?? const [];
  final subjects = ref.watch(subjectsListProvider).asData?.value ?? const [];
  final colors =
      ref.watch(subjectAccentOverridesProvider).asData?.value ?? const {};
  final byId = {for (final subject in subjects) subject.id: subject};
  return [
    for (final exam in exams)
      if (byId[exam.subjectId] case final subject?)
        CalendarExamMarker(
          id: exam.id,
          startTime: exam.startTime,
          endTime: exam.endTime,
          color: colors[exam.subjectId] ?? subject.defaultColor,
          label:
              '${exam.kind.label}, ${subject.name}, ${DateFormat.Hm().format(exam.startTime)} bis ${DateFormat.Hm().format(exam.endTime)}',
        ),
  ];
});
