import 'package:chronoapp/features/homework/domain/models/homework_task.dart';
import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/core/widgets/main_shell_scaffold.dart';
import 'package:chronoapp/core/widgets/main_tab_reselect.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_subject.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/homework/domain/models/homework_peer_suggestion.dart';
import 'package:chronoapp/features/homework/presentation/providers/homework_providers.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_child_permissions.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_page_header.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_peer_suggestion_tile.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_create_form_sheet.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_task_swipe_to_delete.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_exam_switch.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_section_empty_state.dart';
import 'package:chronoapp/features/exams/presentation/exam_list.dart';
import 'package:chronoapp/features/exams/presentation/exam_form_sheet.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeworkPage extends ConsumerStatefulWidget {
  const HomeworkPage({super.key});

  @override
  ConsumerState<HomeworkPage> createState() => _HomeworkPageState();
}

class _HomeworkPageState extends ConsumerState<HomeworkPage> {
  int _section = 0;

  Future<void> _openCreateSheet(
    BuildContext context, {
    VoidCallback feedback = AppHaptics.light,
  }) async {
    if (AppModalSheetTracker.depth.value > 0) return;
    feedback();
    if (_section == 1) {
      await ExamFormSheet.show(context);
    } else {
      await HomeworkCreateFormSheet.show(context);
    }
  }

  Future<void> _acceptSuggestion(
    BuildContext context,
    WidgetRef ref,
    HomeworkPeerSuggestion suggestion,
  ) async {
    try {
      await ref
          .read(homeworkTasksProvider.notifier)
          .acceptPeerSuggestion(suggestion);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aufgabe konnte nicht übernommen werden.'),
        ),
      );
    }
  }

  Future<bool> _confirmDeleteTask(
    BuildContext context,
    WidgetRef ref,
    String taskId,
  ) async {
    try {
      await ref.read(homeworkTasksProvider.notifier).deleteTask(taskId);
      return true;
    } catch (_) {
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aufgabe konnte nicht gelöscht werden.')),
      );
      return false;
    }
  }

  Future<void> _rejectSuggestion(
    BuildContext context,
    WidgetRef ref,
    HomeworkPeerSuggestion suggestion,
  ) async {
    try {
      await ref
          .read(homeworkTasksProvider.notifier)
          .rejectPeerSuggestion(suggestion);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vorschlag konnte nicht abgelehnt werden.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(mainTabReselectProvider, (_, event) {
      if (event?.tab != MainTab.homework) return;
      resetMainTabToRoot(context);
    });
    final tasksAsync = ref.watch(visibleHomeworkTasksProvider);
    final peerSuggestionsAsync = ref.watch(pendingPeerSuggestionsProvider);
    final readOnly = ref.watch(isGuardianHomeworkReadOnlyProvider);
    final sectionReadOnly = _section == 1
        ? !ref.watch(canCreateSchoolAssessmentProvider)
        : readOnly;
    // Im leeren Zustand bietet der große Plus-Button das Erstellen an; das
    // Plus oben rechts erscheint erst, wenn es Einträge gibt.
    final sectionHasItems = _section == 1
        ? ref.watch(schoolAssessmentsProvider).asData?.value.isNotEmpty ?? false
        : (tasksAsync.asData?.value.isNotEmpty ?? false) ||
              (peerSuggestionsAsync.asData?.value.isNotEmpty ?? false);
    final subjectsAsync = ref.watch(subjectsListProvider);
    final subjectsById = subjectsAsync.asData?.value == null
        ? <String, CalendarSubject>{}
        : {
            for (final subject in subjectsAsync.asData!.value)
              subject.id: subject,
          };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeworkPageHeader(
              hideNativeControls: ref.watch(
                mainShellSearchOverlayVisibleProvider,
              ),
              sectionSwitch: Visibility(
                visible: !ref.watch(mainShellSearchOverlayVisibleProvider),
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: HomeworkExamSwitch(
                  index: _section,
                  onChanged: (index) => setState(() => _section = index),
                ),
              ),
              addLabel: _section == 0 ? 'Neue Hausaufgabe' : 'Neue Prüfung',
              onAddPressed: sectionReadOnly || !sectionHasItems
                  ? null
                  : () => _openCreateSheet(context),
            ),
            Expanded(
              child: _section == 1
                  ? ExamList(onCreate: () => _openCreateSheet(context))
                  : tasksAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, _) => Center(
                        child: Text(
                          'Aufgaben konnten nicht geladen werden.',
                          style: Theme.of(context).textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      data: (tasks) {
                        final peerSuggestions =
                            peerSuggestionsAsync.asData?.value ?? const [];
                        final isLoadingPeer =
                            peerSuggestionsAsync.isLoading &&
                            peerSuggestionsAsync.asData == null;

                        if (tasks.isEmpty && peerSuggestions.isEmpty) {
                          if (isLoadingPeer) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          return HomeworkSectionEmptyState(
                            title: 'Noch keine Hausaufgaben.',
                            message: 'Erstelle deine erste Hausaufgabe.',
                            createTooltip: 'Neue Hausaufgabe erstellen',
                            onCreate: readOnly
                                ? null
                                : () => _openCreateSheet(context),
                          );
                        }

                        final sortedTasks = sortHomeworkTasksByDueDay(
                          tasks,
                          subjectName: (id) => subjectsById[id]?.name ?? '',
                        );
                        final itemCount = peerSuggestions.length + tasks.length;

                        return ListView.builder(
                          padding: EdgeInsets.only(bottom: AppSpacing.l),
                          itemCount: itemCount,
                          itemBuilder: (context, index) {
                            if (index < peerSuggestions.length) {
                              final suggestion = peerSuggestions[index];
                              final subject =
                                  subjectsById[suggestion.subjectId];

                              return HomeworkPeerSuggestionTile(
                                suggestion: suggestion,
                                subject: subject,
                                onAccept: readOnly
                                    ? null
                                    : () => _acceptSuggestion(
                                        context,
                                        ref,
                                        suggestion,
                                      ),
                                onReject: readOnly
                                    ? null
                                    : () => _rejectSuggestion(
                                        context,
                                        ref,
                                        suggestion,
                                      ),
                              );
                            }

                            final task =
                                sortedTasks[index - peerSuggestions.length];
                            final subject = task.subjectId == null
                                ? null
                                : subjectsById[task.subjectId];

                            return HomeworkTaskSwipeToDelete(
                              key: ValueKey(task.id),
                              onEdit: readOnly
                                  ? null
                                  : () => HomeworkCreateFormSheet.show(
                                      context,
                                      task: task,
                                    ),
                              task: task,
                              subject: subject,
                              onToggleCompleted: readOnly
                                  ? null
                                  : (_) {
                                      ref
                                          .read(homeworkTasksProvider.notifier)
                                          .toggleCompleted(task.id);
                                    },
                              onConfirmDelete: readOnly
                                  ? null
                                  : () => _confirmDeleteTask(
                                      context,
                                      ref,
                                      task.id,
                                    ),
                            );
                          },
                        );
                      },
                    ),
            ),
            SizedBox(height: mainShellBottomContentInset(context)),
          ],
        ),
      ),
    );
  }
}
