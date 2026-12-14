import 'package:chronoapp/features/exams/domain/exam_kinds.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('offers Stegreifaufgabe, Schulaufgabe and Referat in that order', () {
    expect(examSelectableKinds, [
      SchoolAssessmentKind.stegreifaufgabe,
      SchoolAssessmentKind.schulaufgabe,
      SchoolAssessmentKind.referat,
    ]);
    expect(examKindOptions(), examSelectableKinds);
  });

  test('keeps a legacy kind selectable when editing such an exam', () {
    expect(examKindOptions(current: SchoolAssessmentKind.klausur), [
      ...examSelectableKinds,
      SchoolAssessmentKind.klausur,
    ]);
    expect(
      examKindOptions(current: SchoolAssessmentKind.referat),
      examSelectableKinds,
    );
  });
}
