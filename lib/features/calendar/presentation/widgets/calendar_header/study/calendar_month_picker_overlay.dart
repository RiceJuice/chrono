import 'dart:math' as math;

import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_view_toggle_style.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_navigation.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_week_layout_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

/// Studienversion R01a-A: Monatsmenü, verankert unter dem Monatstitel.
///
/// Mechanik und Optik wie [CalendarViewModeOverlay] (Tag/Woche-Menü):
/// Abdunklung, Fläche `surfaceContainer`, untere Ecken 15, Ein-/Ausblenden
/// per Deckkraft und Gleiten; gewählter Eintrag wie im Tag/Woche-Menü.
class CalendarMonthPickerOverlay extends StatefulWidget {
  const CalendarMonthPickerOverlay({
    super.key,
    required this.isOpen,
    required this.displayedMonth,
    required this.today,
    required this.onClose,
    required this.onMonthSelected,
    required this.onTodaySelected,
  });

  final bool isOpen;

  /// Monat des Titels (hervorgehoben).
  final DateTime displayedMonth;

  /// Heutiger Tag (Monat mit Punkt).
  final DateTime today;
  final VoidCallback onClose;
  final void Function(int year, int month) onMonthSelected;
  final VoidCallback onTodaySelected;

  static const double maxPanelWidth = 320;

  /// Abstand des Titels vom linken Rand (AppBar-Standard).
  static const double titleLeftInset = NavigationToolbar.kMiddleSpacing;

  @override
  State<CalendarMonthPickerOverlay> createState() =>
      _CalendarMonthPickerOverlayState();
}

/// Übliche deutsche Monatsabkürzungen (DateFormat.MMM liefert sie ohne Punkt).
const _monthAbbreviations = [
  'Jan.',
  'Feb.',
  'März',
  'Apr.',
  'Mai',
  'Juni',
  'Juli',
  'Aug.',
  'Sept.',
  'Okt.',
  'Nov.',
  'Dez.',
];

class _CalendarMonthPickerOverlayState
    extends State<CalendarMonthPickerOverlay> {
  late int _year = widget.displayedMonth.year;

  @override
  void didUpdateWidget(covariant CalendarMonthPickerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && !oldWidget.isOpen) {
      _year = widget.displayedMonth.year;
    }
  }

  bool _yearHasMonths(int year) =>
      year >= calendarFirstMonth.year && year <= calendarLastMonth.year;

  void _changeYear(int delta) {
    final next = _year + delta;
    if (!_yearHasMonths(next)) return;
    HapticFeedback.selectionClick();
    setState(() => _year = next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compactLandscapeChrome = calendarUsePhoneLandscapeChrome(context);
    final topOffset = compactLandscapeChrome
        ? MediaQuery.paddingOf(context).top
        : MediaQuery.paddingOf(context).top + kToolbarHeight;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final panelWidth = math.max(
      0.0,
      math.min(CalendarMonthPickerOverlay.maxPanelWidth, screenWidth - 32),
    );
    final left = CalendarMonthPickerOverlay.titleLeftInset
        .clamp(0.0, math.max(0.0, screenWidth - panelWidth))
        .toDouble();

    return PopScope(
      canPop: !widget.isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.isOpen) widget.onClose();
      },
      child: IgnorePointer(
        ignoring: !widget.isOpen,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: widget.onClose,
              ),
            ),
            Positioned(
              top: topOffset,
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                opacity: widget.isOpen ? 1 : 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onClose,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.18),
                  ),
                ),
              ),
            ),
            Positioned(
              top: topOffset,
              left: left,
              width: panelWidth,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                opacity: widget.isOpen ? 1 : 0,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  offset: widget.isOpen ? Offset.zero : const Offset(0, -0.15),
                  child: Material(
                    elevation: 0,
                    color: Colors.transparent,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(15),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(15),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                        child: _buildContent(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _yearHasMonths(_year - 1)
                  ? () => _changeYear(-1)
                  : null,
              tooltip: 'Vorjahr',
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '$_year',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              onPressed: _yearHasMonths(_year + 1)
                  ? () => _changeYear(1)
                  : null,
              tooltip: 'Folgejahr',
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (var row = 0; row < 4; row++)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 6),
            child: Row(
              children: [
                for (var col = 0; col < 3; col++) ...[
                  if (col > 0) const SizedBox(width: 6),
                  Expanded(child: _buildMonthCell(context, row * 3 + col + 1)),
                ],
              ],
            ),
          ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              widget.onTodaySelected();
            },
            style: TextButton.styleFrom(minimumSize: const Size(64, 44)),
            child: Text(
              'Heute',
              style: TextStyle(color: theme.colorScheme.onSurface),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthCell(BuildContext context, int month) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final toggleStyle = CalendarViewToggleStyle.of(context);
    final date = DateTime(_year, month);
    final enabled = isCalendarMonthInRange(date);
    final selected =
        widget.displayedMonth.year == _year &&
        widget.displayedMonth.month == month;
    final isTodayMonth =
        widget.today.year == _year && widget.today.month == month;
    final label = _monthAbbreviations[month - 1];
    final fullName = DateFormat.MMMM('de').format(date);
    final foreground = enabled
        ? scheme.onSurface
        : scheme.onSurface.withValues(alpha: 0.38);
    const radius = BorderRadius.all(
      Radius.circular(CalendarViewToggleStyle.tileRadius),
    );

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: isTodayMonth
          ? '$fullName $_year, aktueller Monat'
          : '$fullName $_year',
      excludeSemantics: true,
      child: Material(
        color: selected ? toggleStyle.selectedTileFill : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: toggleStyle.selectedTileBorder)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  widget.onMonthSelected(_year, month);
                }
              : null,
          child: SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                if (isTodayMonth)
                  Positioned(
                    bottom: 5,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: foreground,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
