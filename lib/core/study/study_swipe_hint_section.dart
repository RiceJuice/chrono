import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_swipe_hint_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_swipe_hint.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abschnitt „Wisch-Hinweis“ im Menü „Studienmodus“: setzt das kurze
/// Wackeln der Kalenderleiste für die nächste Person zurück. Wirkt sofort,
/// unabhängig von „Übernehmen“.
class StudySwipeHintSection extends ConsumerWidget {
  const StudySwipeHintSection({super.key});

  static const Key resetTileKey = ValueKey<String>('study-swipe-hint-reset');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final platform = theme.platform;
    final isApple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final pending = ref.watch(calendarSwipeHintPendingProvider).asData?.value;
    final delaySeconds = CalendarSwipeHint.startDelay.inSeconds;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final status = switch (pending) {
      true when reduceMotion =>
        'Bereit, aber „Bewegung reduzieren“ ist an: Die Leiste wackelt nicht.',
      true =>
        'Bereit: $delaySeconds Sekunden nach dem Öffnen des Kalenders wackelt '
            'die Leiste oben einmal nach rechts und links.',
      false => 'Bereits gezeigt oder selbst gewischt.',
      null => 'Status wird geladen …',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text('Wisch-Hinweis', style: theme.textTheme.titleSmall),
        ),
        StudyCardSurface(
          child: ListTile(
            key: resetTileKey,
            leading: Icon(
              isApple ? CupertinoIcons.arrow_left_right : Icons.swipe,
            ),
            title: const Text('Wisch-Hinweis zurücksetzen'),
            onTap: () =>
                ref.read(calendarSwipeHintPendingProvider.notifier).reset(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            status,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }
}
