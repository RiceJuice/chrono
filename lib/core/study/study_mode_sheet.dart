import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/study_live_activity_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Öffnet das Menü „Studienmodus“ (drei Taps auf die Version im
/// Einstellungs-Footer). Nur für die Testleitung; Teilnehmer sehen davon
/// nichts.
///
/// „Studienzeit setzen“ und „Echte Zeit“ schließen das Menü. Die neue Zeit
/// gilt erst, wenn das Menü zu ist: So baut sich die Oberfläche nicht unter
/// dem offenen Menü neu auf, und die App springt sichtbar auf den neuen Tag.
Future<void> showStudyModeSheet(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final choice = await AppModalSheet.show<StudyTimeChoice>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const StudyModeSheet(),
  );
  if (choice == null) return;
  // Erst das Ausblenden des Menüs abwarten, dann die Zeit umstellen.
  await Future<void>.delayed(
    kAppModalSheetMotion.reverseDuration ?? Duration.zero,
  );
  await applyStudyTimeChoice(container.read(appClockProvider.notifier), choice);
}

class StudyModeSheet extends StatelessWidget {
  const StudyModeSheet({super.key});

  static const Key closeButtonKey = ValueKey<String>('study-mode-close');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = appSheetViewMediaQuery(context).viewPadding.bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    // Kopfzeile außerhalb der Scrollfläche: Dort greift das Wischen nach
    // unten immer und schließt das Menü.
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Studienmodus',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  key: closeButtonKey,
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Fertig'),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StudyTimeSection(
                    // Im Menü: schließen und die Zeit danach anwenden.
                    onChoice: (choice) => Navigator.of(context).pop(choice),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  const StudyLiveActivitySection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
