import 'package:flutter/material.dart';

enum SchoolAssessmentKind {
  schulaufgabe,
  referat,
  stegreifaufgabe,
  muendlicheNote,
  klausur,
}

extension SchoolAssessmentKindLabels on SchoolAssessmentKind {
  String get label => switch (this) {
    SchoolAssessmentKind.schulaufgabe => 'Schulaufgabe',
    SchoolAssessmentKind.referat => 'Referat',
    SchoolAssessmentKind.stegreifaufgabe => 'Stegreifaufgabe',
    SchoolAssessmentKind.muendlicheNote => 'Mündliche Note',
    SchoolAssessmentKind.klausur => 'Klausur',
  };

  IconData get icon => switch (this) {
    SchoolAssessmentKind.schulaufgabe => Icons.quiz_outlined,
    SchoolAssessmentKind.referat => Icons.record_voice_over_outlined,
    SchoolAssessmentKind.stegreifaufgabe => Icons.bolt_outlined,
    SchoolAssessmentKind.muendlicheNote => Icons.record_voice_over_outlined,
    SchoolAssessmentKind.klausur => Icons.quiz_outlined,
  };

  String get previewTooltipSuffix => switch (this) {
    SchoolAssessmentKind.schulaufgabe => 'Schulaufgabe in einer Woche',
    SchoolAssessmentKind.referat => 'Referat in einer Woche',
    SchoolAssessmentKind.stegreifaufgabe => 'Stegreifaufgabe in einer Woche',
    SchoolAssessmentKind.muendlicheNote => 'Mündliche Note in einer Woche',
    SchoolAssessmentKind.klausur => 'Klausur in einer Woche',
  };
}

SchoolAssessmentKind? schoolAssessmentKindFromJson(String? value) {
  return switch (value) {
    'schulaufgabe' => SchoolAssessmentKind.schulaufgabe,
    'referat' => SchoolAssessmentKind.referat,
    'stegreifaufgabe' => SchoolAssessmentKind.stegreifaufgabe,
    'muendliche_note' => SchoolAssessmentKind.muendlicheNote,
    'klausur' => SchoolAssessmentKind.klausur,
    _ => null,
  };
}

String schoolAssessmentKindToJson(SchoolAssessmentKind kind) {
  return switch (kind) {
    SchoolAssessmentKind.schulaufgabe => 'schulaufgabe',
    SchoolAssessmentKind.referat => 'referat',
    SchoolAssessmentKind.stegreifaufgabe => 'stegreifaufgabe',
    SchoolAssessmentKind.muendlicheNote => 'muendliche_note',
    SchoolAssessmentKind.klausur => 'klausur',
  };
}
