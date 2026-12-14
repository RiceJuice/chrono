import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_section_empty_state.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/exams/presentation/exam_form_sheet.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:chronoapp/features/exams/presentation/exam_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExamList extends ConsumerWidget {
  const ExamList({super.key, required this.onCreate});

  /// Öffnet das Formular für eine neue Prüfung.
  final VoidCallback onCreate;

  Future<bool> _delete(
    BuildContext context,
    WidgetRef ref,
    SchoolAssessment exam,
  ) async {
    if (!ref.read(canCreateSchoolAssessmentProvider)) return false;
    try {
      await ref.read(schoolAssessmentActionsProvider).delete(exam.id);
      return true;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Prüfung konnte nicht gelöscht werden.'),
          ),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsListProvider).asData?.value ?? [];
    final overrides =
        ref.watch(subjectAccentOverridesProvider).asData?.value ?? {};
    final canEdit = ref.watch(canCreateSchoolAssessmentProvider);
    final scheme = Theme.of(context).colorScheme;
    return ref
        .watch(schoolAssessmentsProvider)
        .when(
          loading: () =>
              const Center(child: CircularProgressIndicator.adaptive()),
          error: (_, _) => const Center(
            child: Text('Prüfungen konnten nicht geladen werden.'),
          ),
          data: (items) {
            if (items.isEmpty) {
              return HomeworkSectionEmptyState(
                title: 'Noch keine Prüfungen.',
                message: 'Erstelle deine erste Prüfung.',
                createTooltip: 'Neue Prüfung erstellen',
                onCreate: canEdit ? onCreate : null,
              );
            }
            final sorted = [...items]
              ..sort((a, b) => a.startTime.compareTo(b.startTime));
            return ListView.builder(
              padding: const EdgeInsets.only(bottom: AppSpacing.l),
              itemCount: sorted.length,
              itemBuilder: (context, index) {
                final exam = sorted[index];
                final subject = subjects
                    .where((s) => s.id == exam.subjectId)
                    .firstOrNull;
                final localizations = MaterialLocalizations.of(context);
                final date = localizations.formatFullDate(exam.startTime);
                final start = localizations.formatTimeOfDay(
                  TimeOfDay.fromDateTime(exam.startTime),
                );
                final end = localizations.formatTimeOfDay(
                  TimeOfDay.fromDateTime(exam.endTime),
                );
                final tile = _ExamTile(
                  key: ValueKey(exam.id),
                  exam: exam,
                  subjectName: subject?.name ?? 'Fach',
                  color:
                      overrides[exam.subjectId] ??
                      subject?.defaultColor ??
                      scheme.primary,
                  dateLabel: '$date · $start – $end',
                );
                return canEdit
                    ? ExamActions(
                        key: ValueKey('exam-actions-${exam.id}'),
                        title:
                            '${exam.kind.label} · ${subject?.name ?? 'Fach'}',
                        onEdit: () => ExamFormSheet.show(context, exam: exam),
                        onDelete: () => _delete(context, ref, exam),
                        child: tile,
                      )
                    : tile;
              },
            );
          },
        );
  }
}

/// Listeneintrag mit derselben Typografie wie die Hausaufgaben-Einträge.
class _ExamTile extends StatelessWidget {
  const _ExamTile({
    super.key,
    required this.exam,
    required this.subjectName,
    required this.color,
    required this.dateLabel,
  });

  final SchoolAssessment exam;
  final String subjectName;
  final Color color;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contentColor = Theme.of(context).colorScheme.onSurface;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.s,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(exam.kind.icon, size: 24, color: color),
            ),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s),
                      Expanded(
                        child: Text(
                          subjectName,
                          style: textTheme.labelMedium?.copyWith(
                            color: contentColor.withValues(alpha: 0.8),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    exam.kind.label,
                    style: textTheme.titleMedium?.copyWith(color: contentColor),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    dateLabel,
                    style: textTheme.labelMedium?.copyWith(
                      color: contentColor.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
