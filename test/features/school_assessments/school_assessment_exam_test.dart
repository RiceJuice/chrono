import 'package:chronoapp/features/school_assessments/data/school_assessment_repository.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_schedule_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026, 12, 10, 8);
  final end = DateTime(2026, 12, 10, 9, 30);
  SchoolAssessment exam({String profileId = 'owner'}) => SchoolAssessment(
    id: 'exam',
    profileId: profileId,
    kind: SchoolAssessmentKind.klausur,
    subjectId: 'math',
    scheduledAt: start,
    endedAt: end,
    scheduleSource: SchoolAssessmentScheduleSource.customDate,
    createdAt: start,
  );

  test('all assessment kinds retain their storage identity', () {
    for (final kind in SchoolAssessmentKind.values) {
      expect(
        schoolAssessmentKindFromJson(schoolAssessmentKindToJson(kind)),
        kind,
      );
    }
    expect(
      schoolAssessmentKindFromJson('referat'),
      SchoolAssessmentKind.referat,
    );
    expect(SchoolAssessmentKind.muendlicheNote.label, 'Mündliche Note');
    expect(SchoolAssessmentKind.klausur.label, 'Klausur');
  });

  test('legacy rows retain their start and default to one lesson', () {
    final old = SchoolAssessment.fromRow({
      'id': 'old',
      'profile_id': 'owner',
      'kind': 'schulaufgabe',
      'subject_id': 'math',
      'scheduled_at': start.toUtc().toIso8601String(),
      'schedule_source': 'lesson_slot',
      'created_at': start.toUtc().toIso8601String(),
    });
    expect(old.startTime, start);
    expect(old.endTime, start.add(const Duration(minutes: 45)));
  });

  test('explicit end survives decoding and edits preserve ownership', () {
    final value = exam().copyWith(kind: SchoolAssessmentKind.muendlicheNote);
    expect(value.id, 'exam');
    expect(value.profileId, 'owner');
    expect(value.endTime, end);
    final decoded = SchoolAssessment.fromRow({
      'id': 'exam',
      'profile_id': 'owner',
      'kind': 'klausur',
      'subject_id': 'math',
      'scheduled_at': start.toUtc().toIso8601String(),
      'ended_at': end.toUtc().toIso8601String(),
      'schedule_source': 'custom_date',
      'created_at': start.toUtc().toIso8601String(),
    });
    expect(decoded.startTime, start);
    expect(decoded.endTime, end);
  });

  test('empty subjects and non-positive durations are rejected', () {
    for (final invalidEnd in [
      start,
      start.subtract(const Duration(minutes: 1)),
    ]) {
      expect(
        () => SchoolAssessmentRepository.validateSchedule(
          subjectId: 'math',
          startTime: start,
          endTime: invalidEnd,
        ),
        throwsArgumentError,
      );
    }
    expect(
      () => SchoolAssessmentRepository.validateSchedule(
        subjectId: ' ',
        startTime: start,
        endTime: end,
      ),
      throwsArgumentError,
    );
  });

  test('owner changes and guardian writes are rejected', () {
    void check(String profile, String? writable) =>
        SchoolAssessmentRepository.validateOwner(
          profileId: profile,
          writableProfileId: writable,
        );
    expect(() => check('owner', 'owner'), returnsNormally);
    expect(() => check('other', 'owner'), throwsStateError);
    expect(() => check('owner', 'other'), throwsStateError);
    expect(() => check('owner', null), throwsStateError);
    expect(() => check('', ''), throwsStateError);
  });
}
