import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';

/// Prüfungsarten, die beim Erstellen einer Prüfung angeboten werden, in
/// Anzeigereihenfolge. Die erste Art ist die Vorauswahl.
const examSelectableKinds = <SchoolAssessmentKind>[
  SchoolAssessmentKind.stegreifaufgabe,
  SchoolAssessmentKind.schulaufgabe,
  SchoolAssessmentKind.referat,
];

/// Auswahl für das Formular. Eine bestehende Prüfung einer anderen (älteren)
/// Art behält diese Art als zusätzliche Option, damit sie beim Bearbeiten
/// nicht unbemerkt umgestellt wird.
List<SchoolAssessmentKind> examKindOptions({SchoolAssessmentKind? current}) => [
  ...examSelectableKinds,
  if (current != null && !examSelectableKinds.contains(current)) current,
];
