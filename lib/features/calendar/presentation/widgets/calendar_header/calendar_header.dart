import 'package:chronoapp/core/study/study_variants.dart';
import 'package:chronoapp/core/widgets/app_hairline_divider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_view_options.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_week_layout_tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'calendar_create_event_button.dart';
import 'calendar_filter_deviation_icon.dart';
import 'calendar_handle.dart';
import 'calendar_view_toggle_style.dart';
import 'custom_table_calendar.dart';
import 'study/calendar_handle_labels.dart';
import 'study/calendar_handle_pills.dart';
import 'study/calendar_month_navigation.dart';
import 'study/calendar_month_title_button.dart';

const _headerMorphDuration = Duration(milliseconds: 420);
const _headerMorphCurve = Cubic(0.2, 0.8, 0.2, 1);
const _landscapeCalendarTopPadding = 12.0;
const _headerBottomRadius = 28.0;

class CalendarHeader extends ConsumerStatefulWidget {
  const CalendarHeader({
    required this.onFilterPressed,
    required this.viewOptions,
    this.onSearchPressed,
    this.onCreatePressed,
    this.viewMode = CalendarViewMode.day,
    this.onViewModeChanged,
    this.onViewMenuPressed,
    this.showCenteredViewControl = true,
    this.weekTimetableMode = false,
    super.key,
  });

  final VoidCallback? onCreatePressed;
  final VoidCallback? onSearchPressed;
  final VoidCallback onFilterPressed;
  final List<CalendarViewOption> viewOptions;
  final CalendarViewMode viewMode;
  final ValueChanged<CalendarViewMode>? onViewModeChanged;
  final VoidCallback? onViewMenuPressed;
  final bool showCenteredViewControl;
  final bool weekTimetableMode;

  @override
  ConsumerState<CalendarHeader> createState() => _CalendarHeaderState();
}

class _CalendarHeaderState extends ConsumerState<CalendarHeader> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  double _dragDelta = 0;
  bool _isHandlePressed = false;

  static const List<CalendarFormat> _formats = <CalendarFormat>[
    CalendarFormat.week,
    CalendarFormat.twoWeeks,
    CalendarFormat.month,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyPendingWeekExpand();
    });
  }

  void _applyPendingWeekExpand() {
    if (!mounted) return;
    if (!ref.read(calendarHeaderWeekExpandRequestProvider)) return;
    if (_calendarFormat != CalendarFormat.week) {
      setState(() => _calendarFormat = CalendarFormat.week);
    }
    ref.read(calendarHeaderWeekExpandRequestProvider.notifier).acknowledge();
  }

  void _changeFormatByDrag({required bool dragDown}) {
    if (widget.weekTimetableMode) return;
    final currentIndex = _formats.indexOf(_calendarFormat);
    if (currentIndex == -1) return;

    final nextIndex = dragDown
        ? (currentIndex + 1).clamp(0, _formats.length - 1)
        : (currentIndex - 1).clamp(0, _formats.length - 1);

    if (nextIndex != currentIndex) {
      setState(() {
        _calendarFormat = _formats[nextIndex];
      });
      HapticFeedback.mediumImpact();
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    _dragDelta += details.delta.dy;
    const threshold = 30.0;

    if (_dragDelta >= threshold) {
      _changeFormatByDrag(dragDown: true);
      _dragDelta = 0;
    } else if (_dragDelta <= -threshold) {
      _changeFormatByDrag(dragDown: false);
      _dragDelta = 0;
    }
  }

  void _onVerticalDragStart(DragStartDetails details) {
    setState(() {
      _isHandlePressed = true;
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    _dragDelta = 0;
    setState(() {
      _isHandlePressed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(calendarHeaderWeekExpandRequestProvider, (previous, next) {
      if (!next) return;
      _applyPendingWeekExpand();
    });

    final usePhoneLandscapeChrome = calendarUsePhoneLandscapeChrome(context);
    final titleDay = ref.watch(selectedDayProvider);
    final monthName = DateFormat.MMMM('de').format(titleDay);
    final weekNumber = _isoWeekNumber(titleDay);
    final calendarFormat = widget.weekTimetableMode
        ? CalendarFormat.week
        : _calendarFormat;
    final selectedViewOption = calendarViewOptionFor(widget.viewMode);
    final navVariant = ref.watch(studyVariantProvider(StudyFeature.nav));
    final useMonthTitleMenu =
        StudyNavVariant.hasMonthTitleMenu(navVariant) &&
            !widget.weekTimetableMode;
    final monthPickerOpen =
        useMonthTitleMenu && ref.watch(calendarMonthPickerOpenProvider);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: widget.weekTimetableMode
          ? null
          : _onVerticalDragStart,
      onVerticalDragUpdate: widget.weekTimetableMode
          ? null
          : _onVerticalDragUpdate,
      onVerticalDragEnd: widget.weekTimetableMode ? null : _onVerticalDragEnd,
      child: AnimatedSize(
        duration: _headerMorphDuration,
        curve: _headerMorphCurve,
        alignment: Alignment.topCenter,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(_headerBottomRadius),
            ),
          ),
          child: Column(
            children: [
              if (!usePhoneLandscapeChrome) ...[
                AppBar(
                  toolbarHeight: widget.weekTimetableMode ? 50 : kToolbarHeight,
                  title: useMonthTitleMenu
                      ? CalendarMonthTitleButton(
                          monthName: monthName,
                          isOpen: monthPickerOpen,
                          baseStyle: Theme.of(context).textTheme.headlineLarge,
                          onPressed: _toggleMonthPicker,
                          transitionBuilder: (child) =>
                              _buildTitleSwitcher(child),
                        )
                      : _buildTitleSwitcher(
                          AnimatedScale(
                            duration: _headerMorphDuration,
                            curve: _headerMorphCurve,
                            scale: widget.weekTimetableMode ? 0.98 : 1,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              monthName,
                              key: ValueKey<String>(monthName),
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                          ),
                        ),
                  flexibleSpace: widget.showCenteredViewControl
                      ? SafeArea(
                          bottom: false,
                          child: Center(
                            child: _CalendarViewSegmentedControl(
                              value: widget.viewMode,
                              options: widget.viewOptions,
                              onChanged: (value) {
                                if (value == widget.viewMode) return;
                                HapticFeedback.selectionClick();
                                widget.onViewModeChanged?.call(value);
                              },
                            ),
                          ),
                        )
                      : null,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  shadowColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  backgroundColor:
                      Theme.of(context).colorScheme.surfaceContainer,
                  actions: [
                    if (!widget.showCenteredViewControl &&
                        widget.onViewMenuPressed != null)
                      _CalendarViewMenuButton(
                        option: selectedViewOption,
                        onPressed: widget.onViewMenuPressed!,
                      ),
                    if (widget.onCreatePressed != null)
                      CalendarCreateEventButton(
                        onPressed: widget.onCreatePressed!,
                      ),
                    CalendarFilterDeviationIcon(
                      onPressed: widget.onFilterPressed,
                    ),
                    if (widget.onSearchPressed != null)
                      IconButton(
                        onPressed: widget.onSearchPressed,
                        tooltip: 'Suchen',
                        icon: const Icon(Icons.search),
                      ),
                  ],
                ),
              ],
              if (usePhoneLandscapeChrome)
                const SizedBox(height: _landscapeCalendarTopPadding),
              AnimatedSize(
                duration: _headerMorphDuration,
                curve: _headerMorphCurve,
                alignment: Alignment.topCenter,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CustomTableCalendar(
                      calendarFormat: calendarFormat,
                      weekTimetableMode: widget.weekTimetableMode,
                      leftGutterWidth: widget.weekTimetableMode
                          ? kCalendarTimelineGutterWidth
                          : 0,
                      onFormatChanged: (format) {
                        if (widget.weekTimetableMode) return;
                        if (_calendarFormat == format) return;
                        setState(() {
                          _calendarFormat = format;
                        });
                        HapticFeedback.mediumImpact();
                      },
                    ),
                    AnimatedPositioned(
                      duration: _headerMorphDuration,
                      curve: _headerMorphCurve,
                      left: widget.weekTimetableMode
                          ? 0
                          : -kCalendarTimelineGutterWidth,
                      top: 0,
                      width: kCalendarTimelineGutterWidth,
                      child: IgnorePointer(
                        ignoring: !widget.weekTimetableMode,
                        child: AnimatedOpacity(
                          duration: _headerMorphDuration,
                          curve: _headerMorphCurve,
                          opacity: widget.weekTimetableMode ? 1 : 0,
                          child: AnimatedScale(
                            duration: _headerMorphDuration,
                            curve: _headerMorphCurve,
                            scale: widget.weekTimetableMode ? 1 : 0.94,
                            alignment: Alignment.centerRight,
                            child: _CalendarWeekNumberGutter(
                              weekNumber: weekNumber,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: _headerMorphDuration,
                reverseDuration: _headerMorphDuration,
                switchInCurve: _headerMorphCurve,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final curvedAnimation = CurvedAnimation(
                    parent: animation,
                    curve: _headerMorphCurve,
                    reverseCurve: Curves.easeInCubic,
                  );
                  return FadeTransition(
                    opacity: curvedAnimation,
                    child: SizeTransition(
                      sizeFactor: curvedAnimation,
                      axisAlignment: -1,
                      child: child,
                    ),
                  );
                },
                child: widget.weekTimetableMode
                    ? const SizedBox(
                        key: ValueKey<String>('week-header-spacer'),
                        height: 10,
                      )
                    : usePhoneLandscapeChrome
                        ? const SizedBox.shrink()
                        : StudyNavVariant.hasHandlePills(navVariant)
                        ? CalendarHandlePills(
                            key: const ValueKey<String>('day-header-pills'),
                            focusedDay: ref.watch(focusedDayProvider),
                            weekFormat: calendarFormat != CalendarFormat.month,
                            isHandlePressed: _isHandlePressed,
                            onNavigate: _navigateByPills,
                            onHandleTapDown: (_) {
                              setState(() {
                                _isHandlePressed = true;
                              });
                            },
                            onHandleTapUp: (_) {
                              setState(() {
                                _isHandlePressed = false;
                              });
                            },
                            onHandleTapCancel: () {
                              setState(() {
                                _isHandlePressed = false;
                              });
                            },
                          )
                        : StudyNavVariant.hasHandleLabels(navVariant)
                        ? CalendarHandleLabels(
                            key: const ValueKey<String>('day-header-labels'),
                            focusedDay: ref.watch(focusedDayProvider),
                            weekFormat: calendarFormat != CalendarFormat.month,
                            isHandlePressed: _isHandlePressed,
                            onNavigate: _navigateByPills,
                            transitionBuilder: _buildTitleSwitcher,
                            onHandleTapDown: (_) {
                              setState(() {
                                _isHandlePressed = true;
                              });
                            },
                            onHandleTapUp: (_) {
                              setState(() {
                                _isHandlePressed = false;
                              });
                            },
                            onHandleTapCancel: () {
                              setState(() {
                                _isHandlePressed = false;
                              });
                            },
                          )
                        : CalendarHandle(
                            key: const ValueKey<String>('day-header-handle'),
                            isPressed: _isHandlePressed,
                            onTapDown: (_) {
                              setState(() {
                                _isHandlePressed = true;
                              });
                            },
                            onTapUp: (_) {
                              setState(() {
                                _isHandlePressed = false;
                              });
                            },
                            onTapCancel: () {
                              setState(() {
                                _isHandlePressed = false;
                              });
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitleSwitcher(Widget child) {
    return AnimatedSwitcher(
      duration: _headerMorphDuration,
      switchInCurve: _headerMorphCurve,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: _headerMorphCurve,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curvedAnimation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.12),
              end: Offset.zero,
            ).animate(curvedAnimation),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  /// Studienmodus R01a-C und R01a-D: Wechsel um [offset] Monate bzw. Wochen,
  /// mit derselben Tagesauswahl wie beim Wischen im Raster.
  void _navigateByPills(int offset) {
    final weekFormat = _calendarFormat != CalendarFormat.month;
    if (!isCalendarPageInRange(
      ref.read(focusedDayProvider),
      weekFormat: weekFormat,
      offset: offset,
    )) {
      return;
    }
    selectCalendarDay(
      ref,
      calendarSwipeTargetDay(
        focusedDay: ref.read(focusedDayProvider),
        selectedDay: ref.read(selectedDayProvider),
        weekFormat: weekFormat,
        offset: offset,
      ),
    );
  }

  /// Studienmodus R01a-A: Monatsmenü am Titel öffnen/schließen.
  void _toggleMonthPicker() {
    HapticFeedback.mediumImpact();
    final isOpen = ref.read(calendarMonthPickerOpenProvider);
    if (!isOpen) {
      ref.read(calendarViewModeOverlayOpenProvider.notifier).set(isOpen: false);
    }
    ref.read(calendarMonthPickerOpenProvider.notifier).set(isOpen: !isOpen);
  }

  int _isoWeekNumber(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
    final firstThursday = DateTime(thursday.year, 1, 4);
    final weekOneThursday = firstThursday.add(
      Duration(days: DateTime.thursday - firstThursday.weekday),
    );

    return 1 + thursday.difference(weekOneThursday).inDays ~/ 7;
  }
}

/// Dezente Kalenderwoche links neben dem Wochenkopf — auf Höhe der Wochentage.
class _CalendarWeekNumberGutter extends StatelessWidget {
  const _CalendarWeekNumberGutter({required this.weekNumber});

  final int weekNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final weekdayStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurface.withValues(alpha: 0.55),
      fontWeight: FontWeight.w600,
    );
    final weekNumberStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurface.withValues(alpha: 0.65),
      fontWeight: FontWeight.w600,
    );

    return SizedBox(
      height: kCalendarWeekDayHeaderHeight,
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 4, right: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: kCalendarDaysOfWeekHeight,
                    width: double.infinity,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Transform.translate(
                        offset: const Offset(
                          0,
                          kCalendarWeekdayLabelOffsetY,
                        ),
                        child: Text('KW', style: weekdayStyle),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: kCalendarDayRowHeight,
                    width: double.infinity,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text('$weekNumber', style: weekNumberStyle),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AppHairlineDivider.vertical(indent: 8, endIndent: 8),
        ],
      ),
    );
  }
}

class _CalendarViewSegmentedControl extends StatelessWidget {
  const _CalendarViewSegmentedControl({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final CalendarViewMode value;
  final List<CalendarViewOption> options;
  final ValueChanged<CalendarViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final toggleStyle = CalendarViewToggleStyle.of(context);
    final textStyle = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
    );

    final controlWidth = (options.length * 92.0).clamp(184.0, 320.0).toDouble();

    return SizedBox(
      width: controlWidth,
      child: CupertinoSlidingSegmentedControl<CalendarViewMode>(
        groupValue: value,
        padding: const EdgeInsets.all(3),
        backgroundColor: toggleStyle.track,
        thumbColor: toggleStyle.thumb,
        onValueChanged: (nextValue) {
          if (nextValue == null) return;
          onChanged(nextValue);
        },
        children: {
          for (final option in options)
            option.mode: _CalendarViewSegment(
              label: option.label,
              style: textStyle?.copyWith(
                color: option.mode == value
                    ? toggleStyle.selectedForeground
                    : toggleStyle.unselectedForeground,
              ),
            ),
        },
      ),
    );
  }
}

class _CalendarViewMenuButton extends StatelessWidget {
  const _CalendarViewMenuButton({
    required this.option,
    required this.onPressed,
  });

  final CalendarViewOption option;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: 'Ansicht: ${option.label}',
      icon: Icon(option.icon),
    );
  }
}

class _CalendarViewSegment extends StatelessWidget {
  const _CalendarViewSegment({required this.label, required this.style});

  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
  }
}
