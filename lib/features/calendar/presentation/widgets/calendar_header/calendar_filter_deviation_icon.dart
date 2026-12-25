import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'calendar_view_summary.dart';

/// Icon-Glyphe (24 dp) sitzt zentriert im 48-dp-[IconButton].
const double _kIconGlyphSize = 24;
const double _kIconSlotInset = (kMinInteractiveDimension - _kIconGlyphSize) / 2;

/// Durchmesser des Abweichungspunkts oben rechts an der Glyphe.
const double kFilterDeviationDotSize = 8;

/// Öffnet das Fenster "Kalender-Ansicht". Weicht die Ansicht vom Profil ab,
/// sitzt oben rechts an der Glyphe ein kleiner Punkt in der Signalfarbe.
class CalendarFilterDeviationIcon extends ConsumerWidget {
  const CalendarFilterDeviationIcon({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deviates = ref.watch(
      calendarFiltersProvider.select(calendarViewHasDeviation),
    );
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: kMinInteractiveDimension,
      height: kMinInteractiveDimension,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            onPressed: onPressed,
            tooltip: deviates
                ? 'Kalender-Ansicht, weicht vom Profil ab'
                : 'Kalender-Ansicht',
            icon: const Icon(Icons.calendar_month_outlined),
          ),
          if (deviates)
            Positioned(
              key: const ValueKey<String>('calendar-view-deviation-dot'),
              left:
                  _kIconSlotInset +
                  _kIconGlyphSize -
                  kFilterDeviationDotSize / 2 -
                  1,
              top: _kIconSlotInset - kFilterDeviationDotSize / 2 + 1,
              child: IgnorePointer(
                child: Container(
                  width: kFilterDeviationDotSize,
                  height: kFilterDeviationDotSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.tertiary,
                    border: Border.all(
                      color: scheme.surfaceContainer,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
