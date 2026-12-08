import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/study_live_activity_section.dart';
import 'package:flutter/material.dart';

/// Öffnet das Menü „Studienmodus“ (drei Taps auf die Version im
/// Einstellungs-Footer). Nur für die Testleitung; Teilnehmer sehen davon
/// nichts.
Future<void> showStudyModeSheet(BuildContext context) {
  return AppModalSheet.show<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const StudyModeSheet(),
  );
}

class StudyModeSheet extends StatelessWidget {
  const StudyModeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Studienmodus', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Monatswechsel fest: Monatsname öffnet die Monatsauswahl, '
              'Nachbarmonate stehen am Griff.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            const StudyTimeSection(),
            const SizedBox(height: 24),
            const StudyLiveActivitySection(),
          ],
        ),
      ),
    );
  }
}
