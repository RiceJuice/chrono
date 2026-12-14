import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_subject.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';

/// Ersetzt an einem Tag alle Unterrichtsstunden, die sich mit einer Prüfung
/// zeitlich überschneiden, durch einen einzigen Eintrag für die Prüfung.
///
/// Der Ersatz übernimmt Raum und Klasse der überdeckten Stunde desselben
/// Fachs (sonst der ersten überdeckten Stunde) und läuft genau über den
/// Prüfungszeitraum. Er beginnt zur Prüfungszeit, sodass die Lesson-Card die
/// Prüfung über den bestehenden Fach-und-Beginn-Schlüssel anzeigt. Prüfungen
/// ohne überdeckte Stunde ändern nichts. Andere Eintragsarten bleiben stehen.
List<CalendarEntry> replaceLessonsCoveredByExams({
  required List<CalendarEntry> entries,
  required Iterable<SchoolAssessment> exams,
  required Map<String, CalendarSubject> subjectsById,
}) {
  if (entries.isEmpty) return entries;
  final replaced = <CalendarEntry>{};
  final additions = <CalendarEntry>[];
  final sortedExams = [...exams]
    ..sort((a, b) => a.startTime.compareTo(b.startTime));
  for (final exam in sortedExams) {
    if (!exam.endTime.isAfter(exam.startTime)) continue;
    final covered = [
      for (final entry in entries)
        if (entry.type == CalendarEntryType.lesson &&
            !replaced.contains(entry) &&
            entry.startTime.isBefore(exam.endTime) &&
            entry.endTime.isAfter(exam.startTime))
          entry,
    ];
    if (covered.isEmpty) continue;
    final subjectId = exam.subjectId.trim();
    final base =
        covered
            .where((entry) => entry.subjectId?.trim() == subjectId)
            .firstOrNull ??
        covered.first;
    final sameSubject = base.subjectId?.trim() == subjectId;
    final subject = subjectsById[subjectId];
    replaced.addAll(covered);
    additions.add(
      CalendarEntry(
        id: 'exam:${exam.id}',
        eventName: sameSubject
            ? base.eventName
            : subject?.name ?? base.eventName,
        location: base.location,
        startTime: exam.startTime,
        endTime: exam.endTime,
        accentColor: sameSubject
            ? base.accentColor
            : subject?.defaultColor ?? base.accentColor,
        type: CalendarEntryType.lesson,
        schoolTrack: base.schoolTrack,
        className: base.className,
        userId: base.userId,
        subjectId: subjectId,
      ),
    );
  }
  if (additions.isEmpty) return entries;
  // Ersatz-Einträge nach Beginn einsortieren, ohne die Reihenfolge der
  // übrigen Einträge anzutasten.
  final result = <CalendarEntry>[];
  var next = 0;
  for (final entry in entries) {
    if (replaced.contains(entry)) continue;
    while (next < additions.length &&
        additions[next].startTime.isBefore(entry.startTime)) {
      result.add(additions[next++]);
    }
    result.add(entry);
  }
  result.addAll(additions.skip(next));
  return result;
}
