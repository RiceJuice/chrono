import 'package:chronoapp/core/widgets/app_glass_icon_button.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/exams/presentation/exam_form_sheet.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:chronoapp/features/exams/presentation/exam_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExamList extends ConsumerWidget {
  const ExamList({super.key});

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
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Noch keine Prüfungen.',
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        if (canEdit) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Erstelle deine erste Prüfung.',
                            style: Theme.of(context).textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          AppGlassIconButton(
                            tooltip: 'Neue Prüfung erstellen',
                            onPressed: () => ExamFormSheet.show(context),
                            icon: Icons.add,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }
            final sorted = [...items]
              ..sort((a, b) => a.startTime.compareTo(b.startTime));
            return ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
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
                final tile = ListTile(
                  key: ValueKey(exam.id),
                  leading: Icon(
                    exam.kind.icon,
                    color:
                        overrides[exam.subjectId] ??
                        subject?.defaultColor ??
                        scheme.primary,
                  ),
                  title: Text(
                    '${exam.kind.label} · ${subject?.name ?? 'Fach'}',
                  ),
                  subtitle: Text('$date\n$start – $end'),
                  isThreeLine: true,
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
