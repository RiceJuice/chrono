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
import 'package:chronoapp/features/exams/presentation/exam_list.dart';
import 'package:chronoapp/features/exams/presentation/exam_form_sheet.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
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
              title: _section == 0 ? 'Hausaufgaben' : 'Prüfungen',
              addLabel: _section == 0 ? 'Neue Hausaufgabe' : 'Neue Prüfung',
              onAddPressed: sectionReadOnly
                  ? null
                  : () => _openCreateSheet(context),
            ),
            Expanded(
              child: _section == 1
                  ? const ExamList()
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

                          return _HomeworkEmptyState(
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
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.s,
                AppSpacing.xl,
                mainShellBottomContentInset(context) + AppSpacing.s,
              ),
              child: Visibility(
                visible: !ref.watch(mainShellSearchOverlayVisibleProvider),
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: HomeworkExamSwitch(
                  index: _section,
                  onChanged: (index) => setState(() => _section = index),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeworkEmptyState extends ConsumerWidget {
  const _HomeworkEmptyState({required this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const accent = Color(0xFF0B4AA5);
    final useNativeGlass =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS) &&
        PlatformVersion.shouldUseNativeGlass;
    // Der native Glass-Button ist eine Platform View und scheint sonst durch
    // das Such-Overlay der Shell. Solange es sichtbar ist, bleibt er gemountet
    // (kein erneutes Laden beim Schließen), wird aber nicht gezeichnet.
    final searchOverlayVisible = ref.watch(
      mainShellSearchOverlayVisibleProvider,
    );
    final flutterButton = IconButton.filled(
      tooltip: 'Neue Hausaufgabe erstellen',
      enableFeedback: false,
      style: IconButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: Color(0x26FFFFFF))),
      ),
      onPressed: onCreate,
      icon: const Icon(CupertinoIcons.plus, size: 27),
    );

    return Padding(
      padding: EdgeInsets.zero,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Noch keine Hausaufgaben.',
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              if (onCreate != null) ...[
                const SizedBox(height: AppSpacing.s),
                Text(
                  'Erstelle deine erste Hausaufgabe.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox.square(
                  dimension: 64,
                  child: useNativeGlass
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            if (searchOverlayVisible) flutterButton,
                            Visibility(
                              visible: !searchOverlayVisible,
                              maintainState: true,
                              maintainAnimation: true,
                              maintainSize: true,
                              child: Tooltip(
                                message: 'Neue Hausaufgabe erstellen',
                                child: CNButton.icon(
                                  icon: const CNSymbol(
                                    'plus',
                                    size: 27,
                                    color: Colors.white,
                                  ),
                                  tint: accent,
                                  onPressed: onCreate,
                                  config: const CNButtonConfig(
                                    style: CNButtonStyle.prominentGlass,
                                    width: 64,
                                    minHeight: 64,
                                    borderRadius: 32,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : flutterButton,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
