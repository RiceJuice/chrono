import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../event_form_style.dart';

/// Eingebetteter Kalender (kein Popup).
///
/// Auf Apple-Geraeten im Stil des grafischen iOS-Kalenders, sonst Material.
class EventInlineDatePicker extends StatelessWidget {
  const EventInlineDatePicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    if (eventFormUsesCupertino(context)) {
      return _AppleInlineCalendar(
        selected: AppDateTime.localDay(value),
        onChanged: (day) {
          AppHaptics.selection();
          onChanged(day);
        },
      );
    }
    return CalendarDatePicker(
      initialDate: AppDateTime.localDay(value),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      currentDate: AppDateTime.todayLocal(),
      onDateChanged: (picked) {
        AppHaptics.selection();
        onChanged(AppDateTime.localDay(picked));
      },
    );
  }
}

class _AppleInlineCalendar extends StatefulWidget {
  const _AppleInlineCalendar({required this.selected, required this.onChanged});

  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  @override
  State<_AppleInlineCalendar> createState() => _AppleInlineCalendarState();
}

class _AppleInlineCalendarState extends State<_AppleInlineCalendar> {
  static final DateFormat _monthFormat = DateFormat('MMMM y', 'de');
  static const _weekdays = ['MO', 'DI', 'MI', 'DO', 'FR', 'SA', 'SO'];
  static const double _cellHeight = 44;

  late DateTime _month;

  /// Richtung der letzten Monatsaenderung fuer die Slide-Animation.
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.selected.year, widget.selected.month);
  }

  @override
  void didUpdateWidget(covariant _AppleInlineCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final s = widget.selected;
    if (s.year != oldWidget.selected.year ||
        s.month != oldWidget.selected.month) {
      final target = DateTime(s.year, s.month);
      if (target != _month) {
        _direction = target.isAfter(_month) ? 1 : -1;
        _month = target;
      }
    }
  }

  void _shiftMonth(int delta) {
    AppHaptics.selection();
    setState(() {
      _direction = delta;
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tint = eventFormTint(context);
    final label = eventFormLabel(context);
    final tertiary = CupertinoColors.tertiaryLabel.resolveFrom(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.l,
        AppSpacing.xs,
        AppSpacing.s,
        AppSpacing.m,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() < 200) return;
          _shiftMonth(velocity < 0 ? 1 : -1);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Text(
                    _capitalize(_monthFormat.format(_month)),
                    style: eventFormBodyStyle(
                      context,
                    ).copyWith(fontWeight: FontWeight.w600, color: label),
                  ),
                  const Spacer(),
                  _ChevronButton(
                    icon: CupertinoIcons.chevron_left,
                    semanticLabel: 'Vorheriger Monat',
                    color: tint,
                    onTap: () => _shiftMonth(-1),
                  ),
                  _ChevronButton(
                    icon: CupertinoIcons.chevron_right,
                    semanticLabel: 'Nächster Monat',
                    color: tint,
                    onTap: () => _shiftMonth(1),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(
                right: AppSpacing.s,
                bottom: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  for (final day in _weekdays)
                    Expanded(
                      child: Text(
                        day,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tertiary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final incoming = child.key == ValueKey(_month);
                  final dx = (incoming ? 0.25 : -0.25) * _direction;
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(dx, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                child: _MonthGrid(
                  key: ValueKey(_month),
                  month: _month,
                  selected: widget.selected,
                  cellHeight: _cellHeight,
                  onSelected: widget.onChanged,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    super.key,
    required this.month,
    required this.selected,
    required this.cellHeight,
    required this.onSelected,
  });

  final DateTime month;
  final DateTime selected;
  final double cellHeight;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final tint = eventFormTint(context);
    final label = eventFormLabel(context);
    final today = AppDateTime.todayLocal();

    final first = DateTime(month.year, month.month);
    final leading = first.weekday - DateTime.monday;
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final rows = ((leading + daysInMonth) / 7).ceil();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < rows; row++)
          SizedBox(
            height: cellHeight,
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _dayCell(
                      context,
                      dayNumber: row * 7 + col - leading + 1,
                      daysInMonth: daysInMonth,
                      today: today,
                      tint: tint,
                      label: label,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _dayCell(
    BuildContext context, {
    required int dayNumber,
    required int daysInMonth,
    required DateTime today,
    required Color tint,
    required Color label,
  }) {
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return const SizedBox.shrink();
    }
    final day = DateTime(month.year, month.month, dayNumber);
    final isSelected = DateUtils.isSameDay(day, selected);
    final isToday = DateUtils.isSameDay(day, today);

    final Color textColor;
    if (isSelected) {
      textColor = tint;
    } else if (isToday) {
      textColor = tint;
    } else {
      textColor = label;
    }

    return Semantics(
      button: true,
      selected: isSelected,
      label: DateFormat('d. MMMM y', 'de').format(day),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(day),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected
                  ? tint.withValues(alpha: 0.16)
                  : Colors.transparent,
            ),
            child: Text(
              '$dayNumber',
              style: TextStyle(
                fontSize: 20,
                letterSpacing: 0.38,
                fontWeight: isSelected || isToday
                    ? FontWeight.w600
                    : FontWeight.w400,
                color: textColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChevronButton extends StatelessWidget {
  const _ChevronButton({
    required this.icon,
    required this.semanticLabel,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: Icon(icon, size: 20, color: color, semanticLabel: semanticLabel),
    );
  }
}
