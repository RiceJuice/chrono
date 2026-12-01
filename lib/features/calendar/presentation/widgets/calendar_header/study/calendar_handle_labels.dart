import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_handle.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_navigation.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_week_layout_tokens.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

/// Studienmodus R01a-D: Nachbarmonate als blasse Schrift neben dem Griff.
///
/// `[Vormonat] [Griff 56 dp] [Folgemonat]` in der Höhe der bisherigen
/// Griffzeile. Die Beschriftungen sind reiner Text mit Pfeil, ohne Knopf,
/// Ripple, Hintergrund oder Rahmen. Tippen wechselt um eine Seite (Monat bzw.
/// im Wochenformat Woche). Der Griff in der Mitte ist derselbe Strich mit
/// derselben Press-Animation wie in [CalendarHandle]; vertikales Ziehen wirkt
/// nur dort, auf den Beschriftungen wird es abgefangen.
class CalendarHandleLabels extends StatelessWidget {
  const CalendarHandleLabels({
    super.key,
    required this.focusedDay,
    required this.weekFormat,
    required this.isHandlePressed,
    required this.onNavigate,
    required this.transitionBuilder,
    this.onHandleTapDown,
    this.onHandleTapUp,
    this.onHandleTapCancel,
  });

  final DateTime focusedDay;
  final bool weekFormat;
  final bool isHandlePressed;

  /// Wechsel um [offset] Seiten (−1 oder 1).
  final ValueChanged<int> onNavigate;

  /// Überblendung beim Namenswechsel (dieselbe wie beim Monatstitel).
  final Widget Function(Widget child) transitionBuilder;
  final GestureTapDownCallback? onHandleTapDown;
  final GestureTapUpCallback? onHandleTapUp;
  final GestureTapCancelCallback? onHandleTapCancel;

  /// Innenabstände des Griffs in [CalendarHandle] (oben 8, unten 10).
  static const double handleTopPadding = 8;
  static const double handleBottomPadding = 10;
  static const double handleStrokeHeight = 5;

  /// Höhe der bisherigen Griffzeile: 8 + 5 + 10 = 23 dp.
  static const double rowHeight =
      handleTopPadding + handleStrokeHeight + handleBottomPadding;
  static const double handleSlotWidth = 56;

  /// Gleicher horizontaler Innenabstand wie das Kalenderraster (Zellrand).
  static const double horizontalInset = kCalendarDayCellMargin;

  static const double fontSize = 12;
  static const double iconSize = 14;
  static const double iconGap = 2;
  static const double pressedOpacity = 0.5;

  /// Deckkraft von `onSurfaceVariant`; ergibt in Hell und Dunkel >= 3:1
  /// gegen `surfaceContainer` (siehe Test).
  static const double labelAlpha = 0.6;

  static Color labelColor(ColorScheme scheme) =>
      scheme.onSurfaceVariant.withValues(alpha: labelAlpha);

  /// Sichtbarer Name der Nachbarseite: Monatsname bzw. „KW 47“, ohne Jahr.
  static String labelFor(
    DateTime focusedDay, {
    required bool weekFormat,
    required int offset,
  }) {
    final start = calendarPageStart(
      focusedDay,
      weekFormat: weekFormat,
      offset: offset,
    );
    if (weekFormat) return 'KW ${isoWeekNumber(start)}';
    return DateFormat.MMMM('de').format(start);
  }

  static String semanticLabelFor(
    DateTime focusedDay, {
    required bool weekFormat,
    required int offset,
  }) {
    final start = calendarPageStart(
      focusedDay,
      weekFormat: weekFormat,
      offset: offset,
    );
    if (weekFormat) return 'Zur Woche ${isoWeekNumber(start)} wechseln';
    return 'Zum ${DateFormat.MMMM('de').format(start)} wechseln';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: rowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: horizontalInset),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _label(-1)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: onHandleTapDown,
              onTapUp: onHandleTapUp,
              onTapCancel: onHandleTapCancel,
              child: SizedBox(
                width: handleSlotWidth,
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: handleTopPadding,
                    bottom: handleBottomPadding,
                  ),
                  child: Center(
                    child: CalendarHandlePill(isPressed: isHandlePressed),
                  ),
                ),
              ),
            ),
            Expanded(child: _label(1)),
          ],
        ),
      ),
    );
  }

  Widget _label(int offset) {
    final inRange = isCalendarPageInRange(
      focusedDay,
      weekFormat: weekFormat,
      offset: offset,
    );
    if (!inRange) return const SizedBox.shrink();
    return _NeighborLabel(
      text: labelFor(focusedDay, weekFormat: weekFormat, offset: offset),
      semanticLabel: semanticLabelFor(
        focusedDay,
        weekFormat: weekFormat,
        offset: offset,
      ),
      isNext: offset > 0,
      onTap: () => onNavigate(offset),
      transitionBuilder: transitionBuilder,
    );
  }
}

class _NeighborLabel extends StatefulWidget {
  const _NeighborLabel({
    required this.text,
    required this.semanticLabel,
    required this.isNext,
    required this.onTap,
    required this.transitionBuilder,
  });

  final String text;
  final String semanticLabel;
  final bool isNext;
  final VoidCallback onTap;
  final Widget Function(Widget child) transitionBuilder;

  @override
  State<_NeighborLabel> createState() => _NeighborLabelState();
}

class _NeighborLabelState extends State<_NeighborLabel> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = CalendarHandleLabels.labelColor(theme.colorScheme);
    final alignment = widget.isNext
        ? Alignment.centerRight
        : Alignment.centerLeft;
    final icon = Icon(
      widget.isNext ? Icons.chevron_right : Icons.chevron_left,
      size: CalendarHandleLabels.iconSize,
      color: color,
    );
    final text = Text(
      widget.text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: CalendarHandleLabels.fontSize,
        fontWeight: FontWeight.w400,
        color: color,
      ),
    );
    const gap = SizedBox(width: CalendarHandleLabels.iconGap);
    final fittedText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: text,
    );

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        // Vertikales Ziehen gehört nur dem Griff: hier abfangen, damit es
        // nicht beim Kalenderkopf (Monat ↔ Woche) ankommt.
        onVerticalDragUpdate: (_) {},
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          opacity: _pressed ? CalendarHandleLabels.pressedOpacity : 1,
          child: Padding(
            // Mitte der Schrift auf Höhe der Griffmitte (8 + 2,5 dp von oben).
            padding: const EdgeInsets.only(
              bottom:
                  CalendarHandleLabels.handleBottomPadding -
                  CalendarHandleLabels.handleTopPadding,
            ),
            child: widget.transitionBuilder(
              KeyedSubtree(
                key: ValueKey<String>(widget.text),
                // Nur die Schrift wird bei Bedarf verkleinert (nie Ellipsis),
                // der Pfeil bleibt 14 dp.
                child: Row(
                  mainAxisAlignment: widget.isNext
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.start,
                  children: widget.isNext
                      ? [Flexible(child: fittedText), gap, icon]
                      : [icon, gap, Flexible(child: fittedText)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
