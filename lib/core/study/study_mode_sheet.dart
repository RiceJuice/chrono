import 'package:chronoapp/core/study/study_swipe_hint_section.dart';
import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/study_live_activity_section.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Menü „Studienmodus“: Kopfzeile mit Schließen, darunter die Abschnitte
/// zum Scrollen und unten fest der Knopf „Übernehmen“.
///
/// Die neue Studienzeit wirkt erst mit „Übernehmen“; danach schließt sich
/// das Menü. Schließen ohne Übernehmen verwirft die Auswahl.
class StudyModeSheet extends ConsumerStatefulWidget {
  const StudyModeSheet({super.key});

  static const Key applyButtonKey = ValueKey<String>('study-mode-apply');
  static const Key closeButtonKey = ValueKey<String>('study-mode-close');

  @override
  ConsumerState<StudyModeSheet> createState() => _StudyModeSheetState();
}

class _StudyModeSheetState extends ConsumerState<StudyModeSheet> {
  final _draft = StudyTimeDraft();
  var _applying = false;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  /// Setzt die Studienzeit, schließt das Menü sofort und startet danach die
  /// Live Activity zur neuen Zeit. Das Ergebnis meldet eine Snackbar.
  Future<void> _apply() async {
    setState(() => _applying = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final controls = ref.read(studyLiveActivityControlsProvider);
    final label =
        '${formatStudyDay(_draft.value)}, '
        '${formatStudyClock(_draft.value)}';
    await _draft.apply(ref);
    if (!mounted) return;
    if (navigator.canPop()) navigator.pop();

    String liveActivity;
    try {
      liveActivity = studyLiveActivityResultText(await controls.startNow());
    } catch (_) {
      liveActivity = 'Live Activity konnte nicht starten';
    }
    messenger?.showSnackBar(
      SnackBar(content: Text('Studienzeit gilt ab $label. $liveActivity')),
    );
  }

  void _close() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final platform = theme.platform;
    final isApple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    // Das Sheet blendet das Bottom-Padding aus; Home-Indikator selbst lesen.
    final bottomInset =
        appSheetViewMediaQuery(context).viewPadding.bottom + AppSpacing.l;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Studienmodus',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  key: StudyModeSheet.closeButtonKey,
                  tooltip: 'Schließen',
                  onPressed: _close,
                  icon: Icon(
                    isApple ? CupertinoIcons.xmark_circle_fill : Icons.close,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StudyTimeSection(draft: _draft),
                  const SizedBox(height: AppSpacing.xl * 1.5),
                  const StudyLiveActivitySection(),
                  const SizedBox(height: AppSpacing.xl * 1.5),
                  const StudySwipeHintSection(),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset),
            child: FilledButton(
              key: StudyModeSheet.applyButtonKey,
              onPressed: _applying ? null : _apply,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text('Übernehmen'),
            ),
          ),
        ],
      ),
    );
  }
}
