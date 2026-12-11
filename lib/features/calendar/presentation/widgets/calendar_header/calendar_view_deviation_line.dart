import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/haptics/app_haptics.dart';
import '../../providers/calendar_providers.dart';
import '../event_list/modals/base_bottom_modal.dart';
import 'calendar_view_summary.dart';
import 'study/calendar_month_title_button.dart';

/// Abstand links, damit der Text am Monatsnamen beginnt: Titelabstand der
/// AppBar plus Innenabstand von [CalendarMonthTitleButton].
const double kCalendarDeviationLineInsetStart =
    NavigationToolbar.kMiddleSpacing +
    CalendarMonthTitleButton.horizontalPadding;

/// Höhe der Zeile, entspricht der Mindest-Tippfläche des Schließen-Symbols.
const double kCalendarDeviationLineHeight = 44;

/// Zusätzlicher Abstand zwischen Monatszeile und Abweichungszeile.
const double kCalendarDeviationLineGapTop = 8;

/// Schlichte Zeile unter der Monatszeile, solange die Kalender-Ansicht vom
/// Profil abweicht und das Fenster "Kalender-Ansicht" zu ist:
/// Punkt, "Ansicht: ..." und ein Symbol, das alles auf das Profil zurücksetzt.
class CalendarViewDeviationLine extends ConsumerWidget {
  const CalendarViewDeviationLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(
      calendarFiltersProvider.select(calendarViewDeviationLabel),
    );
    final sheetOpen = ref.watch(calendarViewSheetOpenProvider);
    final visibleLabel = sheetOpen ? null : label;
    final duration =
        kCalendarBottomSheetMotion.duration ??
        const Duration(milliseconds: 300);
    final curve = kCalendarBottomSheetMotion.curve ?? Curves.easeInOut;

    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: kCalendarBottomSheetMotion.reverseDuration ?? duration,
      switchInCurve: curve,
      switchOutCurve: curve,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SizeTransition(
          sizeFactor: animation,
          axisAlignment: -1,
          child: child,
        ),
      ),
      child: visibleLabel == null
          ? const SizedBox(
              key: ValueKey<String>('calendar-view-deviation-none'),
              width: double.infinity,
            )
          : _DeviationLineContent(
              key: const ValueKey<String>('calendar-view-deviation-line'),
              label: visibleLabel,
              onReset: () {
                AppHaptics.selection();
                ref.read(calendarFiltersProvider.notifier).resetToDefaults();
              },
            ),
    );
  }
}

class _DeviationLineContent extends StatelessWidget {
  const _DeviationLineContent({
    super.key,
    required this.label,
    required this.onReset,
  });

  final String label;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final signal = scheme.tertiary;

    return SizedBox(
      width: double.infinity,
      height: kCalendarDeviationLineHeight + kCalendarDeviationLineGapTop,
      child: Padding(
        padding: const EdgeInsets.only(
          left: kCalendarDeviationLineInsetStart,
          right: 4,
          top: kCalendarDeviationLineGapTop,
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: signal),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: signal),
              ),
            ),
            SizedBox(
              width: kCalendarDeviationLineHeight,
              height: kCalendarDeviationLineHeight,
              child: IconButton(
                onPressed: onReset,
                tooltip: 'Zurück zu meinem Profil',
                padding: EdgeInsets.zero,
                iconSize: 16,
                icon: Icon(Icons.close_rounded, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
