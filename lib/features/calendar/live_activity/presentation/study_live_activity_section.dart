import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'schedule_live_activity_bootstrap.dart';

/// Steuerung der Live Activities aus dem Menü „Studienmodus“ (R12).
abstract interface class StudyLiveActivityControls {
  Future<StudyLiveActivityStartResult> startNow();

  Future<void> endAll();
}

class _BootstrapLiveActivityControls implements StudyLiveActivityControls {
  const _BootstrapLiveActivityControls();

  @override
  Future<StudyLiveActivityStartResult> startNow() async {
    final bootstrap = ScheduleLiveActivityBootstrap.current;
    if (bootstrap == null) return StudyLiveActivityStartResult.unavailable;
    return bootstrap.startNow();
  }

  @override
  Future<void> endAll() async {
    await ScheduleLiveActivityBootstrap.current?.endAll();
  }
}

final studyLiveActivityControlsProvider = Provider<StudyLiveActivityControls>(
  (ref) => const _BootstrapLiveActivityControls(),
);

/// Kurzer Text zum Ergebnis von [StudyLiveActivityControls.startNow].
String studyLiveActivityResultText(StudyLiveActivityStartResult result) {
  return switch (result) {
    StudyLiveActivityStartResult.started => 'Live Activity läuft',
    StudyLiveActivityStartResult.nothingDue =>
      'Zur geltenden Zeit gibt es keine Stunde und keinen Termin',
    StudyLiveActivityStartResult.disabled =>
      'Live Activities sind in den iOS-Einstellungen ausgeschaltet',
    StudyLiveActivityStartResult.unavailable =>
      'Live Activities sind hier nicht verfügbar',
  };
}

/// Abschnitt „Live Activities“ im Menü „Studienmodus“. Mit „Übernehmen“
/// startet die Live Activity automatisch; die Knöpfe hier sind nur für
/// Sonderfälle (neu starten, alles beenden).
class StudyLiveActivitySection extends ConsumerStatefulWidget {
  const StudyLiveActivitySection({super.key});

  @override
  ConsumerState<StudyLiveActivitySection> createState() =>
      _StudyLiveActivitySectionState();
}

class _StudyLiveActivitySectionState
    extends ConsumerState<StudyLiveActivitySection> {
  bool _busy = false;
  String? _status;

  Future<void> _run(Future<String> Function() action) async {
    setState(() => _busy = true);
    String status;
    try {
      status = await action();
    } catch (_) {
      status = 'Das hat nicht geklappt';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status;
    });
  }

  Future<String> _startNow() async {
    final result = await ref.read(studyLiveActivityControlsProvider).startNow();
    return studyLiveActivityResultText(result);
  }

  Future<String> _endAll() async {
    await ref.read(studyLiveActivityControlsProvider).endAll();
    return 'Alle Live Activities beendet. Neue starten erst mit „Live '
        'Activity jetzt starten“ oder einer neuen Studienzeit.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text('Live Activities', style: theme.textTheme.titleSmall),
        ),
        StudyCardSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                enabled: !_busy,
                leading: const Icon(Icons.play_circle_outline),
                title: const Text('Live Activity jetzt starten'),
                onTap: () => _run(_startNow),
              ),
              const Divider(height: 1, indent: 16),
              ListTile(
                enabled: !_busy,
                leading: const Icon(Icons.stop_circle_outlined),
                title: const Text('Alle Live Activities beenden'),
                onTap: () => _run(_endAll),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            _status ??
                'Startet mit „Übernehmen“ automatisch zur neuen Studienzeit.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }
}
