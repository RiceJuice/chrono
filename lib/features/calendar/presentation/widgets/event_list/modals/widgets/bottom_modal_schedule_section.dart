import 'dart:async';

import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/chrono_page_carousel.dart';
import 'package:chronoapp/core/widgets/event_schedule_scroll_coordinator.dart';
import 'package:chronoapp/features/calendar/domain/schedule_day_pages.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/schedule_list_filter_provider.dart';
import 'package:chronoapp/features/calendar/domain/filter/event_schedule_filter.dart';
import 'package:chronoapp/features/calendar/domain/models/event_schedule.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/theme/calendar_presentation_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/calendar_now_anchor.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/event_bottom_modal_typography.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/event_modal_sticky_header.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/schedule_day_switcher.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/schedule_scroll_edge_hint.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// iOS-Systemblau für Ablauf-Filter-Chips.
const Color _kScheduleFilterChipBlue = Color(0xFF007AFF);

class BottomModalScheduleSection extends ConsumerStatefulWidget {
  const BottomModalScheduleSection({
    super.key,
    required this.schedules,
    this.eventLayout = false,
    this.scrollable = false,
    this.sheetScrollController,
    this.scrollCoordinator,
    this.stickyImages,
    this.stickyTitleBlock,
    this.scrollableDetailBlock,
    this.scrollableDetailBuilder,
    this.stickyHeaderSurfaceColor,
    this.dayPages,
    this.initialDayIndex = 0,
  });

  final List<EventSchedule> schedules;
  final bool eventLayout;
  final bool scrollable;
  final ScrollController? sheetScrollController;
  final EventScheduleScrollCoordinator? scrollCoordinator;

  /// Scrollt weg — nur bei [scrollable] + [stickyHeaderSurfaceColor].
  final Widget? stickyImages;

  /// Nur Event-Titel — gepinnt.
  final Widget? stickyTitleBlock;

  /// Beschreibung, Eckdaten, Notiz — scrollt zwischen Titel und Ablauf.
  final Widget? scrollableDetailBlock;

  /// Wie [scrollableDetailBlock], aber abhängig vom gewählten Reisetag (Index);
  /// hat Vorrang, sobald Tagesseiten gezeigt werden.
  final Widget Function(int dayIndex)? scrollableDetailBuilder;

  /// Sheet-Hintergrund für den gepinnten Block.
  final Color? stickyHeaderSurfaceColor;

  /// Mehrtägige Reise: Punkte je Reisetag. Mit mindestens zwei Tagen (und
  /// [scrollable]) erscheint der Ablauf als Tageskarussell.
  final List<ScheduleDayPage>? dayPages;

  /// Startseite des Tageskarussells.
  final int initialDayIndex;

  @override
  ConsumerState<BottomModalScheduleSection> createState() =>
      _BottomModalScheduleSectionState();
}

class _BottomModalScheduleSectionState
    extends ConsumerState<BottomModalScheduleSection>
    with SingleTickerProviderStateMixin {
  EventScheduleListFilter _filter = EventScheduleListFilter.all;

  static const Duration _collapseDuration = Duration(milliseconds: 420);
  static const Curve _collapseCurve = Curves.easeInOutCubic;
  static const double _scrollUpHintOffsetThreshold = 8;

  final ScrollController _scheduleScrollController = ScrollController();
  GlobalKey _nowAnchorKey = GlobalKey();
  bool _didInitialScroll = false;

  /// Nutzer hat die Liste berührt — ausstehende Anker-Sprünge abbrechen.
  bool _userAdjustedScheduleScroll = false;

  late final AnimationController _scrollUpHintPulseController;
  ScrollController? _attachedScrollController;
  double _lastScrollOffset = 0;
  bool _showScrollUpHint = false;
  bool _scrollHintHasHiddenAbove = false;

  PageController? _dayController;
  int _dayIndex = 0;
  bool _dayAnimating = false;

  bool get _useDayCarousel =>
      widget.scrollable && (widget.dayPages?.length ?? 0) > 1;

  ScrollController? get _activeScrollController => widget.scrollable
      ? widget.sheetScrollController
      : _scheduleScrollController;

  @override
  void initState() {
    super.initState();
    _scrollUpHintPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    widget.scrollCoordinator?.onUserScroll = _cancelPendingAnchorJump;
    _attachActiveScrollListener();
    if (_useDayCarousel) {
      _dayIndex = widget.initialDayIndex.clamp(0, widget.dayPages!.length - 1);
      _dayController = PageController(initialPage: _dayIndex);
    }
    final persisted = ref.read(scheduleListFilterProvider).value;
    if (persisted != null) {
      _filter = persisted;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryScheduleInitialAnchorJump();
    });
  }

  @override
  void didUpdateWidget(covariant BottomModalScheduleSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollCoordinator != widget.scrollCoordinator) {
      oldWidget.scrollCoordinator?.onUserScroll = null;
      widget.scrollCoordinator?.onUserScroll = _cancelPendingAnchorJump;
    }
    if (oldWidget.schedules.isEmpty && widget.schedules.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _tryScheduleInitialAnchorJump();
      });
    }
    if (oldWidget.schedules != widget.schedules) {
      _nowAnchorKey = GlobalKey();
    }
    _attachActiveScrollListener();
  }

  @override
  void dispose() {
    _detachActiveScrollListener();
    final dayController = _dayController;
    dayController?.dispose();
    _scrollUpHintPulseController.dispose();
    widget.scrollCoordinator?.onUserScroll = null;
    if (!widget.scrollable) {
      _scheduleScrollController.dispose();
    }
    super.dispose();
  }

  void _attachActiveScrollListener() {
    final controller = _activeScrollController;
    if (controller == _attachedScrollController) return;
    _detachActiveScrollListener();
    _attachedScrollController = controller;
    controller?.addListener(_onActiveScroll);
  }

  void _detachActiveScrollListener() {
    _attachedScrollController?.removeListener(_onActiveScroll);
    _attachedScrollController = null;
  }

  void _onActiveScroll() {
    if (!mounted) return;

    final controller = _activeScrollController;
    if (controller == null || !controller.hasClients || !widget.scrollable) {
      return;
    }

    final offset = controller.offset;
    final scrollingDown = offset > _lastScrollOffset + 0.5;
    _lastScrollOffset = offset;

    final hasHiddenAbove = _scrollHintHasHiddenAbove;
    final pastThreshold = offset > _scrollUpHintOffsetThreshold;
    final shouldShow = hasHiddenAbove && pastThreshold;

    if (scrollingDown && shouldShow) {
      if (!_showScrollUpHint) {
        setState(() => _showScrollUpHint = true);
      }
      if (mounted) {
        unawaited(_scrollUpHintPulseController.forward(from: 0));
      }
    } else if (!shouldShow && _showScrollUpHint) {
      setState(() => _showScrollUpHint = false);
    }
  }

  void _cancelPendingAnchorJump() {
    if (_userAdjustedScheduleScroll) return;
    _userAdjustedScheduleScroll = true;
  }

  bool _shouldContinueAnchorJump() => mounted && !_userAdjustedScheduleScroll;

  void _tryScheduleInitialAnchorJump() {
    if (!mounted || !widget.scrollable || widget.schedules.isEmpty) return;
    final anchorIndex = CalendarNowAnchor.scheduleAnchorIndex(
      widget.schedules,
      isVisible: (schedule) => _isVisible(schedule, _filter),
    );
    _scheduleInitialScrollToNowAnchor(anchorIndex);
  }

  bool _isVisible(EventSchedule schedule, EventScheduleListFilter filter) {
    if (filter == EventScheduleListFilter.all) return true;
    final filters = ref.read(calendarFiltersProvider);
    return eventScheduleMatchesUserProfile(
      schedule: schedule,
      filters: filters,
    );
  }

  bool get _showFilterChips {
    if (!widget.eventLayout || widget.schedules.isEmpty) return false;
    return widget.schedules.any(
      (s) => s.choirs.isNotEmpty || s.voices.isNotEmpty,
    );
  }

  List<EventSchedule> get _filterVisibleSchedules => widget.schedules
      .where((schedule) => _isVisible(schedule, _filter))
      .toList(growable: false);

  int? _anchorScheduleIndex(List<EventSchedule> visibleSchedules) {
    return CalendarNowAnchor.scheduleAnchorIndex(
      widget.schedules,
      isVisible: (schedule) =>
          visibleSchedules.any((item) => item.id == schedule.id),
    );
  }

  bool _jumpToNowAnchor() {
    final controller = _activeScrollController;
    if (!_shouldContinueAnchorJump() ||
        controller == null ||
        !controller.hasClients) {
      return true;
    }
    return CalendarNowAnchor.jumpToAnchor(
      anchorKey: _nowAnchorKey,
      controller: controller,
    );
  }

  void _scheduleInitialScrollToNowAnchor(int? anchorScheduleIndex) {
    if (anchorScheduleIndex == null ||
        !widget.scrollable ||
        _didInitialScroll ||
        _userAdjustedScheduleScroll) {
      return;
    }
    _didInitialScroll = true;

    void runJump() {
      if (!mounted || _userAdjustedScheduleScroll) return;
      CalendarNowAnchor.scheduleInitialJump(
        jump: _jumpToNowAnchor,
        shouldContinue: _shouldContinueAnchorJump,
      );
    }

    final coordinator = widget.scrollCoordinator;
    if (coordinator != null) {
      coordinator.runWhenAnchorScrollViewportReady(runJump);
    } else {
      runJump();
    }
  }

  void _setFilter(EventScheduleListFilter next) {
    if (_filter == next) return;
    AppHaptics.light();
    unawaited(ref.read(scheduleListFilterProvider.notifier).setFilter(next));
    setState(() {
      _filter = next;
      _didInitialScroll = false;
      _userAdjustedScheduleScroll = false;
      _showScrollUpHint = false;
      _lastScrollOffset = 0;
      _nowAnchorKey = GlobalKey();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryScheduleInitialAnchorJump();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.schedules.isEmpty) return const SizedBox.shrink();

    ref.watch(calendarFiltersProvider);

    final scheme = Theme.of(context).colorScheme;
    final gap = widget.eventLayout
        ? EventBottomModalTypography.gapScheduleCards
        : AppSpacing.s;
    final visibleSchedules = _filterVisibleSchedules;
    final visibleCount = visibleSchedules.length;
    final anchorScheduleIndex = widget.scrollable && !_useDayCarousel
        ? _anchorScheduleIndex(visibleSchedules)
        : null;
    _scrollHintHasHiddenAbove =
        anchorScheduleIndex != null && anchorScheduleIndex > 0;

    final header = _ScheduleSectionHeader(
      scheme: scheme,
      eventLayout: widget.eventLayout,
      showFilterChips: _showFilterChips,
      filter: _filter,
      onFilterChanged: _setFilter,
    );

    if (!widget.scrollable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          SizedBox(
            height: widget.eventLayout
                ? EventBottomModalTypography.gapLabelBody
                : AppSpacing.s,
          ),
          _buildStaticList(gap: gap, visibleCount: visibleCount),
        ],
      );
    }

    final useStickyHeader =
        widget.scrollable && widget.stickyHeaderSurfaceColor != null;

    if (useStickyHeader) {
      return SliverMainAxisGroup(
        slivers: [
          if (widget.stickyImages != null)
            EventModalCollapsingImageHeaderSliver(child: widget.stickyImages!),
          if (widget.stickyTitleBlock != null)
            EventModalStickyHeaderSliver(
              backgroundColor: widget.stickyHeaderSurfaceColor!,
              child: widget.stickyTitleBlock!,
            ),
          if (widget.dayPages != null && widget.scrollableDetailBuilder != null)
            SliverToBoxAdapter(
              child: widget.scrollableDetailBuilder!(_dayIndex),
            )
          else if (widget.scrollableDetailBlock != null)
            SliverToBoxAdapter(child: widget.scrollableDetailBlock!),
          EventModalStickyHeaderSliver(
            backgroundColor: widget.stickyHeaderSurfaceColor!,
            allowChildOverflow: true,
            child: _buildStickyAblaufHeader(header),
          ),
          _buildScheduleBody(
            gap: gap,
            anchorScheduleIndex: anchorScheduleIndex,
            visibleCount: visibleCount,
            includeTopPadding: false,
          ),
          const SliverToBoxAdapter(
            child: SizedBox(height: EventBottomModalTypography.contentBottom),
          ),
        ],
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              EventBottomModalTypography.contentHorizontal,
              widget.eventLayout ? EventBottomModalTypography.gapSection : 0,
              EventBottomModalTypography.contentHorizontal,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                header,
                SizedBox(
                  height: widget.eventLayout
                      ? EventBottomModalTypography.gapLabelBody
                      : AppSpacing.s,
                ),
              ],
            ),
          ),
        ),
        _buildScheduleBody(
          gap: gap,
          anchorScheduleIndex: anchorScheduleIndex,
          visibleCount: visibleCount,
        ),
        const SliverToBoxAdapter(
          child: SizedBox(height: EventBottomModalTypography.contentBottom),
        ),
      ],
    );
  }

  Widget _buildScheduleBody({
    required double gap,
    required int? anchorScheduleIndex,
    required int visibleCount,
    bool includeTopPadding = true,
  }) {
    if (_useDayCarousel) return _buildDayCarouselSliver(gap: gap);
    return _buildScheduleSliverList(
      gap: gap,
      anchorScheduleIndex: anchorScheduleIndex,
      visibleCount: visibleCount,
      includeTopPadding: includeTopPadding,
    );
  }

  Future<void> _selectDay(int index) async {
    final controller = _dayController;
    if (controller == null || !controller.hasClients) return;
    setState(() {
      _dayIndex = index;
      _dayAnimating = true;
    });
    try {
      await controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } finally {
      _dayAnimating = false;
    }
    _syncCalendarDay(index);
  }

  /// Der gewählte Reisetag wird auch im Kalender oben ausgewählt, damit man
  /// nach dem Schließen auf diesem Tag steht.
  void _syncCalendarDay(int index) {
    final pages = widget.dayPages;
    if (!mounted || pages == null || index < 0 || index >= pages.length) {
      return;
    }
    ref
        .read(selectedDayProvider.notifier)
        .update(pages[index].day, haptic: false);
  }

  /// Tageskarussell als Box im Sheet-Scroll.
  ///
  /// Oben steht der Tages-Umschalter (scrollt mit dem Inhalt), darunter die
  /// Tagesseiten. Der Ablauf bleibt Teil des vertikalen Sheet-Scrolls (Kopf,
  /// Bilder und Schließen-Geste unverändert). Damit jede Seite eine sinnvolle
  /// Höhe hat, bekommt das Karussell die Höhe der größten Seite: unsichtbare,
  /// aber mitgemessene Kopien aller Seiten bestimmen die Stack-Größe, das
  /// [ChronoPageCarousel] füllt sie. Kein verschachtelter vertikaler Scroll,
  /// daher keine Konflikte mit dem Sheet; Filterwechsel animieren Kopien und
  /// sichtbare Seite gleich.
  Widget _buildDayCarouselSliver({required double gap}) {
    final pages = widget.dayPages!;
    final controller = _dayController!;
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              EventBottomModalTypography.contentHorizontal,
              AppSpacing.xs,
              EventBottomModalTypography.contentHorizontal,
              EventBottomModalTypography.gapLabelBody,
            ),
            child: ScheduleDaySwitcher(
              key: const ValueKey('schedule-day-switcher'),
              labels: [for (final p in pages) scheduleDaySwitcherLabel(p.day)],
              semanticLabels: [
                for (var i = 0; i < pages.length; i++)
                  scheduleDaySemanticLabel(pages[i].day, i, pages.length),
              ],
              selectedIndex: _dayIndex,
              onChanged: _selectDay,
            ),
          ),
          Stack(
            children: [
              for (var i = 0; i < pages.length; i++)
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: _buildDayPage(i, gap),
                ),
              Positioned.fill(
                child: ChronoPageCarousel(
                  controller: controller,
                  itemCount: pages.length,
                  onPageChanged: (index) {
                    if (_dayAnimating) return;
                    setState(() => _dayIndex = index);
                    _syncCalendarDay(index);
                  },
                  itemBuilder: (context, index) => _buildDayPage(index, gap),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayPage(int index, double gap) {
    final scheme = Theme.of(context).colorScheme;
    final pages = widget.dayPages!;
    final page = pages[index];
    final all = widget.schedules;
    final hasVisible = page.schedules.any((s) => _isVisible(s, _filter));

    return Padding(
      key: ValueKey('schedule-day-page-$index'),
      padding: const EdgeInsets.symmetric(
        horizontal: EventBottomModalTypography.contentHorizontal,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < page.schedules.length; i++)
            Builder(
              builder: (context) {
                final schedule = page.schedules[i];
                final globalIndex = all.indexWhere((s) => s.id == schedule.id);
                final next = globalIndex >= 0 && globalIndex + 1 < all.length
                    ? all[globalIndex + 1]
                    : null;
                return _buildScheduleRow(
                  schedule: schedule,
                  nextSchedule: next,
                  gapAfter: gap,
                  isLast: i == page.schedules.length - 1,
                );
              },
            ),
          if (page.schedules.isEmpty)
            Text(
              'Keine Punkte an diesem Tag.',
              style: EventBottomModalTypography.bodyStyle(
                scheme,
              ).copyWith(color: scheme.onSurfaceVariant),
            )
          else if (!hasVisible)
            Text(
              'Keine Termine für dein Profil.',
              style: EventBottomModalTypography.bodyStyle(
                scheme,
              ).copyWith(color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  /// Gepinnter Block: nur „Ablauf“-Zeile inkl. Abstand zur ersten Karte.
  Widget _buildStickyAblaufHeader(Widget scheduleHeader) {
    final scheme = Theme.of(context).colorScheme;
    final surfaceColor = widget.stickyHeaderSurfaceColor ?? scheme.surface;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            EventBottomModalTypography.contentHorizontal,
            0,
            EventBottomModalTypography.contentHorizontal,
            widget.eventLayout
                ? EventBottomModalTypography.gapAfterScheduleHeader
                : 0,
          ),
          child: scheduleHeader,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -ScheduleScrollEdgeHint.height,
          child: ScheduleScrollEdgeHint(
            direction: ScheduleScrollHintDirection.up,
            visible: _showScrollUpHint,
            pulse: _scrollUpHintPulseController,
            surfaceColor: surfaceColor,
            iconColor: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// Ablauf-Einträge als [SliverList] — ein Scroll mit dem Sheet, kein Nested-Scroll.
  Widget _buildScheduleSliverList({
    required double gap,
    required int? anchorScheduleIndex,
    required int visibleCount,
    bool includeTopPadding = true,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final hasLeadGap = anchorScheduleIndex != null && anchorScheduleIndex > 0;
    final showEmptyMine =
        _filter == EventScheduleListFilter.mine && visibleCount == 0;
    final anchorExtra = anchorScheduleIndex != null ? 1 : 0;
    final itemCount =
        widget.schedules.length + anchorExtra + (showEmptyMine ? 1 : 0);

    return SliverPadding(
      padding: EdgeInsets.only(top: includeTopPadding ? 8 : 0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (showEmptyMine && index == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  EventBottomModalTypography.contentHorizontal,
                  8,
                  EventBottomModalTypography.contentHorizontal,
                  0,
                ),
                child: Text(
                  'Keine Termine für dein Profil.',
                  style: EventBottomModalTypography.bodyStyle(
                    scheme,
                  ).copyWith(color: scheme.onSurfaceVariant),
                ),
              );
            }

            final listOffset = showEmptyMine ? 1 : 0;
            final builderIndex = index - listOffset;

            if (anchorScheduleIndex != null &&
                builderIndex == anchorScheduleIndex) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: EventBottomModalTypography.contentHorizontal,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasLeadGap)
                      const SizedBox(
                        height:
                            EventBottomModalTypography.scheduleNowAnchorLeadGap,
                      ),
                    SizedBox(key: _nowAnchorKey, height: 1),
                  ],
                ),
              );
            }

            final scheduleIndex =
                anchorScheduleIndex != null &&
                    builderIndex > anchorScheduleIndex
                ? builderIndex - 1
                : builderIndex;

            return RepaintBoundary(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: EventBottomModalTypography.contentHorizontal,
                ),
                child: _buildScheduleRow(
                  schedule: widget.schedules[scheduleIndex],
                  nextSchedule: scheduleIndex + 1 < widget.schedules.length
                      ? widget.schedules[scheduleIndex + 1]
                      : null,
                  gapAfter: gap,
                  isLast: scheduleIndex == widget.schedules.length - 1,
                ),
              ),
            );
          },
          childCount: itemCount,
          addAutomaticKeepAlives: false,
          addRepaintBoundaries: false,
        ),
      ),
    );
  }

  Widget _buildStaticList({required double gap, required int visibleCount}) {
    final scheme = Theme.of(context).colorScheme;

    return AnimatedSize(
      duration: _collapseDuration,
      curve: _collapseCurve,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < widget.schedules.length; i++)
            _CollapsingScheduleSlot(
              key: ValueKey(widget.schedules[i].id),
              visible: _isVisible(widget.schedules[i], _filter),
              gapAfter: i < widget.schedules.length - 1 ? gap : 0,
              duration: _collapseDuration,
              curve: _collapseCurve,
              child: _ScheduleItemCard(
                schedule: widget.schedules[i],
                nextSchedule: i + 1 < widget.schedules.length
                    ? widget.schedules[i + 1]
                    : null,
                eventLayout: widget.eventLayout,
              ),
            ),
          if (_filter == EventScheduleListFilter.mine && visibleCount == 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s),
              child: Text(
                'Keine Termine für dein Profil.',
                style: EventBottomModalTypography.bodyStyle(
                  scheme,
                ).copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScheduleRow({
    required EventSchedule schedule,
    EventSchedule? nextSchedule,
    required double gapAfter,
    required bool isLast,
  }) {
    return _CollapsingScheduleSlot(
      key: ValueKey('schedule-${schedule.id}'),
      visible: _isVisible(schedule, _filter),
      gapAfter: isLast ? 0 : gapAfter,
      duration: _collapseDuration,
      curve: _collapseCurve,
      child: _ScheduleItemCard(
        schedule: schedule,
        nextSchedule: nextSchedule,
        eventLayout: widget.eventLayout,
        applyPastStyling: CalendarNowAnchor.scheduleApplyPastStyling(schedule),
      ),
    );
  }
}

class _ScheduleSectionHeader extends StatelessWidget {
  const _ScheduleSectionHeader({
    required this.scheme,
    required this.eventLayout,
    required this.showFilterChips,
    required this.filter,
    required this.onFilterChanged,
  });

  final ColorScheme scheme;
  final bool eventLayout;
  final bool showFilterChips;
  final EventScheduleListFilter filter;
  final ValueChanged<EventScheduleListFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          eventLayout ? 'ABLAUF' : 'Ablauf',
          style: eventLayout
              ? EventBottomModalTypography.scheduleSectionLabel(scheme)
              : Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
        ),
        if (showFilterChips) ...[
          const Spacer(),
          _ScheduleFilterChip(
            label: 'Alle',
            selected: filter == EventScheduleListFilter.all,
            onTap: () => onFilterChanged(EventScheduleListFilter.all),
          ),
          const SizedBox(width: EventBottomModalTypography.filterChipGap),
          _ScheduleFilterChip(
            label: 'Meine',
            selected: filter == EventScheduleListFilter.mine,
            onTap: () => onFilterChanged(EventScheduleListFilter.mine),
          ),
        ],
      ],
    );
  }
}

class _ScheduleFilterChip extends StatelessWidget {
  const _ScheduleFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOutCubic,
          padding: EventBottomModalTypography.filterChipPadding,
          decoration: BoxDecoration(
            color: selected
                ? _kScheduleFilterChipBlue
                : _kScheduleFilterChipBlue.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(100),
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOutCubic,
            style: TextStyle(
              fontSize: EventBottomModalTypography.filterChipFontSize,
              fontWeight: FontWeight.w600,
              height: 1.15,
              color: selected ? Colors.white : _kScheduleFilterChipBlue,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

class _CollapsingScheduleSlot extends StatelessWidget {
  const _CollapsingScheduleSlot({
    super.key,
    required this.visible,
    required this.gapAfter,
    required this.duration,
    required this.curve,
    required this.child,
  });

  final bool visible;
  final double gapAfter;
  final Duration duration;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRect(
          child: AnimatedAlign(
            duration: duration,
            curve: curve,
            alignment: Alignment.topCenter,
            heightFactor: visible ? 1 : 0,
            child: AnimatedOpacity(
              duration: Duration(
                milliseconds: (duration.inMilliseconds * 0.65).round(),
              ),
              curve: curve,
              opacity: visible ? 1 : 0,
              child: child,
            ),
          ),
        ),
        AnimatedContainer(
          duration: duration,
          curve: curve,
          height: visible ? gapAfter : 0,
        ),
      ],
    );
  }
}

class _ScheduleItemCard extends StatelessWidget {
  const _ScheduleItemCard({
    required this.schedule,
    this.nextSchedule,
    required this.eventLayout,
    this.applyPastStyling = false,
  });

  final EventSchedule schedule;
  final EventSchedule? nextSchedule;
  final bool eventLayout;
  final bool applyPastStyling;

  String _formatTimeRange() => scheduleTimeRangeLabel(schedule, nextSchedule);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final description = (schedule.description ?? '').trim();
    final location = (schedule.location ?? '').trim();
    final mutedColor = scheme.onSurface.withValues(
      alpha: AppOpacity.secondaryContent,
    );
    final isPast = CalendarNowAnchor.scheduleIsPast(
      schedule,
      next: nextSchedule,
    );
    final usePastStyle = applyPastStyling && isPast;

    if (eventLayout) {
      final baseCardColor = scheme.surfaceContainerHighest;
      final cardColor = usePastStyle
          ? CalendarPresentationTheme.dimmedSurface(context, baseCardColor)
          : baseCardColor;
      final primaryTextColor = usePastStyle
          ? CalendarPresentationTheme.pastTextColor(context)
          : scheme.onSurface;
      final secondaryTextColor = usePastStyle
          ? CalendarPresentationTheme.pastMutedTextColor(context)
          : scheme.onSurface.withValues(alpha: 0.54);

      final titleStyle = EventBottomModalTypography.scheduleCardTitleStyle(
        scheme,
      ).copyWith(color: primaryTextColor);
      final bodyStyle = EventBottomModalTypography.scheduleCardBodyStyle(
        scheme,
      ).copyWith(color: primaryTextColor);
      final timeStyle = EventBottomModalTypography.scheduleCardTimeStyle(
        scheme,
      ).copyWith(color: secondaryTextColor);
      final locationStyle =
          EventBottomModalTypography.scheduleCardLocationStyle(scheme).copyWith(
            color: usePastStyle
                ? CalendarPresentationTheme.pastMutedTextColor(context)
                : EventBottomModalTypography.scheduleCardLocationStyle(
                    scheme,
                  ).color,
          );
      final locationColor = locationStyle.color!;

      return ClipSmoothRect(
        radius: AppSquircle.borderRadius(AppRadius.s),
        child: ColoredBox(
          color: cardColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  EventBottomModalTypography.cardHorizontal,
                  EventBottomModalTypography.cardVertical,
                  EventBottomModalTypography.cardHorizontal,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(schedule.title, style: titleStyle),
                    if (description.isNotEmpty) ...[
                      const SizedBox(
                        height:
                            EventBottomModalTypography.scheduleCardTitleBodyGap,
                      ),
                      Text(description, style: bodyStyle),
                    ],
                  ],
                ),
              ),
              if (location.isNotEmpty)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    EventBottomModalTypography.cardLocationLeft,
                    EventBottomModalTypography.scheduleCardBodyLocationGap,
                    EventBottomModalTypography.cardHorizontal,
                    EventBottomModalTypography.cardVertical,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 18,
                              color: locationColor,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(location, style: locationStyle),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s),
                      Text(_formatTimeRange(), style: timeStyle),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    EventBottomModalTypography.cardHorizontal,
                    EventBottomModalTypography.scheduleCardBodyLocationGap,
                    EventBottomModalTypography.cardHorizontal,
                    EventBottomModalTypography.cardVertical,
                  ),
                  child: Text(_formatTimeRange(), style: timeStyle),
                ),
            ],
          ),
        ),
      );
    }

    final cardColor = usePastStyle
        ? CalendarPresentationTheme.dimmedSurface(
            context,
            scheme.surfaceContainerHighest,
          )
        : scheme.surfaceContainerHighest;
    final pastMuted = CalendarPresentationTheme.pastMutedTextColor(context);

    return ClipSmoothRect(
      radius: AppSquircle.borderRadius(AppRadius.s),
      child: ColoredBox(
        color: cardColor,
        child: Padding(
          padding: AppInsets.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                schedule.title,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: usePastStyle
                      ? CalendarPresentationTheme.pastTextColor(context)
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _formatTimeRange(),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: usePastStyle ? pastMuted : mutedColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (location.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: usePastStyle ? pastMuted : mutedColor,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        location,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: usePastStyle ? pastMuted : mutedColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: usePastStyle ? pastMuted : mutedColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
