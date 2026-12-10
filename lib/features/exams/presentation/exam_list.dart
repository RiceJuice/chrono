import 'package:chronoapp/core/widgets/app_glass_icon_button.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/exams/presentation/exam_form_sheet.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExamList extends ConsumerWidget {
  const ExamList({super.key});

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    SchoolAssessment exam,
  ) async {
    final apple =
        Theme.of(context).platform == TargetPlatform.iOS ||
        Theme.of(context).platform == TargetPlatform.macOS;
    final confirmed = apple
        ? await showCupertinoDialog<bool>(
            context: context,
            builder: (context) => CupertinoAlertDialog(
              title: const Text('Prüfung löschen?'),
              content: const Text(
                'Diese Prüfung wird aus deinem Kalender entfernt.',
              ),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Abbrechen'),
                ),
                CupertinoDialogAction(
                  isDestructiveAction: true,
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Löschen'),
                ),
              ],
            ),
          )
        : await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Prüfung löschen?'),
              content: const Text(
                'Diese Prüfung wird aus deinem Kalender entfernt.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Abbrechen'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Löschen'),
                ),
              ],
            ),
          );
    if (confirmed != true ||
        !context.mounted ||
        !ref.read(canCreateSchoolAssessmentProvider)) {
      return;
    }
    try {
      await ref.read(schoolAssessmentActionsProvider).delete(exam.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Prüfung konnte nicht gelöscht werden.'),
          ),
        );
      }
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
                return ListTile(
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
                  onTap: canEdit
                      ? () => ExamFormSheet.show(context, exam: exam)
                      : null,
                  trailing: canEdit
                      ? IconButton(
                          tooltip: 'Prüfung löschen',
                          icon: Icon(Icons.delete_outline, color: scheme.error),
                          onPressed: () => _delete(context, ref, exam),
                        )
                      : null,
                );
              },
            );
          },
        );
  }
}
