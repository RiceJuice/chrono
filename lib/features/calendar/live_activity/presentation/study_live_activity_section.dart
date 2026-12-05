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

/// Abschnitt „Live Activities“ im Menü „Studienmodus“.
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

  Future<String> _endAll() async {
    await ref.read(studyLiveActivityControlsProvider).endAll();
    return 'Alle Live Activities beendet. Neue starten erst mit „Jetzt '
        'starten“ oder einer neuen Studienzeit.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Live Activities', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Stundenplan und Ablaufplan folgen der geltenden Zeit.',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonal(
                onPressed: _busy ? null : () => _run(_startNow),
                child: const Text(
                  'Jetzt starten',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _run(_endAll),
                child: const Text(
                  'Alle beenden',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
        if (_status != null) ...[
          const SizedBox(height: 8),
          Text(
            _status!,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ],
    );
  }
}
