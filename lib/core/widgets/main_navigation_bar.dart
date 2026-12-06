import 'dart:math' as math;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';

import '../../features/calendar/presentation/providers/calendar_providers.dart';
import '../../features/calendar/presentation/widgets/calendar_header/calendar_filter_bottom_sheet.dart';
import '../../features/calendar/presentation/widgets/search/calendar_search_layer.dart';
import '../../features/settings/presentation/helpers/guardian_child_permissions.dart';
import '../haptics/app_haptics.dart';
import '../time/app_date_time.dart';
import 'app_hairline_divider.dart';
import 'app_modal_sheet.dart';
import 'domspatzen_icon_metrics.dart';
import 'ios_calendar_tab_icons_provider.dart';
import 'ios_glass_tab_bar.dart';
import 'main_tab_reselect.dart';

class MainNavigationBar extends ConsumerStatefulWidget {
  const MainNavigationBar({super.key});

  @override
  ConsumerState<MainNavigationBar> createState() => _MainNavigationBarState();
}

class _MainNavigationBarState extends ConsumerState<MainNavigationBar> {
  bool _iosCalendarIconLoadScheduled = false;

  static const _calendarPath = '/calendar';
  static const _homeworkPath = '/homework';
  static const _settingsPath = '/settings';

  static const _todayLabel = 'Heute';

  static const _iconLabelSpacingOffset = 5.0;
  static const _materialTabIconSlotSize = 28.0;
  static const _materialTabGlyphSize = 22.0;

  int _tabIndexFromLocation(String location, {required bool showHomework}) {
    if (location.startsWith(_settingsPath)) {
      return showHomework ? 2 : 1;
    }
    if (showHomework && location.startsWith(_homeworkPath)) return 1;
    return 0;
  }

  String _routeTargetFromIndex(int index, {required bool showHomework}) {
    if (!showHomework) {
      return index == 1 ? _settingsPath : _calendarPath;
    }
    return switch (index) {
      0 => _calendarPath,
      1 => _homeworkPath,
      _ => _settingsPath,
    };
  }

  void _scheduleIosCalendarIconLoad() {
    if (!_useNativeIosTabBar() || _iosCalendarIconLoadScheduled) {
      return;
    }
    _iosCalendarIconLoadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _iosCalendarIconLoadScheduled = false;
      if (!mounted || !_useNativeIosTabBar()) return;
      ref.read(iosCalendarTabIconsProvider.notifier).ensureLoaded(context);
    });
  }

  void _onDestinationSelected({
    required BuildContext context,
    required String location,
    required int index,
    required bool showHomework,
  }) {
    final target = _routeTargetFromIndex(index, showHomework: showHomework);
    final searchOpen = ref.read(calendarSearchOpenProvider);

    if (target == _calendarPath && searchOpen) {
      AppHaptics.light();
      exitCalendarSearchToCalendarTab(ref, context);
      return;
    }

    if (target == _calendarPath && location == _calendarPath) {
      // Studienversion R00b: heute nach der zentralen Uhr.
      final today = AppDateTime.todayLocal();
      ref.read(selectedDayProvider.notifier).update(today);
      ref.read(focusedDayProvider.notifier).update(today);
      return;
    }
    if (target == location) {
      ref
          .read(mainTabReselectProvider.notifier)
          .reselect(
            target == _homeworkPath ? MainTab.homework : MainTab.settings,
          );
      return;
    }
    if (target != location) {
      AppHaptics.light();
      context.go(target);
    }
  }

  /// Richtung zum heutigen Tag, wenn der Kalender-Tab aktiv ist und ein
  /// anderer Tag gewählt ist; sonst `null` (normales Kalender-Icon).
  _TodayDirection? _todayDirection({
    required String location,
    required bool searchOpen,
  }) {
    if (location != _calendarPath || searchOpen) return null;
    final selected = ref.watch(selectedDayProvider);
    final today = AppDateTime.todayLocal();
    if (AppDateTime.isSameLocalDay(selected, today)) return null;
    return selected.isAfter(today)
        ? _TodayDirection.backward
        : _TodayDirection.forward;
  }

  Widget _tabIconSlot(Widget icon) {
    return Transform.translate(
      offset: const Offset(0, _iconLabelSpacingOffset),
      child: SizedBox(
        width: _materialTabIconSlotSize,
        height: _materialTabIconSlotSize,
        child: Center(child: icon),
      ),
    );
  }

  Color _tabIconColor(BuildContext context, {required bool selected}) {
    final scheme = Theme.of(context).colorScheme;
    return selected ? scheme.primary : scheme.onSurfaceVariant;
  }

  Widget _buildCalendarIcon({
    required BuildContext context,
    required bool selected,
    required double glyphSize,
  }) {
    final assetSize = DomspatzenIconMetrics.assetSizeForGlyph(glyphSize);
    return SvgPicture.asset(
      DomspatzenIconMetrics.assetPath,
      height: assetSize,
      width: assetSize,
      fit: BoxFit.contain,
      colorFilter: ColorFilter.mode(
        _tabIconColor(context, selected: selected),
        BlendMode.srcIn,
      ),
    );
  }

  Widget _buildTodayIcon({
    required BuildContext context,
    required _TodayDirection direction,
    required bool selected,
    required double glyphSize,
  }) {
    return Icon(
      direction == _TodayDirection.backward
          ? Icons.arrow_back_rounded
          : Icons.arrow_forward_rounded,
      size: glyphSize,
      color: _tabIconColor(context, selected: selected),
    );
  }

  Widget _buildHomeworkIcon({
    required BuildContext context,
    required bool selected,
    required double glyphSize,
  }) {
    return Icon(
      selected ? Icons.menu_book : Icons.menu_book_outlined,
      size: glyphSize,
      color: _tabIconColor(context, selected: selected),
    );
  }

  Widget _buildSettingsIcon({
    required BuildContext context,
    required bool selected,
    required double glyphSize,
  }) {
    return Icon(
      selected ? Icons.settings : Icons.settings_outlined,
      size: glyphSize,
      color: _tabIconColor(context, selected: selected),
    );
  }

  Widget _buildMaterialNavigationBar({
    required BuildContext context,
    required String location,
    required int currentIndex,
    required bool showHomework,
  }) {
    final todayDirection = _todayDirection(
      location: location,
      searchOpen: ref.watch(calendarSearchOpenProvider),
    );
    final destinations = <NavigationDestination>[
      if (todayDirection != null)
        NavigationDestination(
          icon: _tabIconSlot(
            _buildTodayIcon(
              context: context,
              direction: todayDirection,
              selected: false,
              glyphSize: _materialTabGlyphSize,
            ),
          ),
          selectedIcon: _tabIconSlot(
            _buildTodayIcon(
              context: context,
              direction: todayDirection,
              selected: true,
              glyphSize: _materialTabGlyphSize,
            ),
          ),
          label: _todayLabel,
          tooltip: 'Zu heute springen',
        )
      else
        NavigationDestination(
          icon: _tabIconSlot(
            _buildCalendarIcon(
              context: context,
              selected: false,
              glyphSize: _materialTabGlyphSize,
            ),
          ),
          selectedIcon: _tabIconSlot(
            _buildCalendarIcon(
              context: context,
              selected: true,
              glyphSize: _materialTabGlyphSize,
            ),
          ),
          label: 'Kalender',
        ),
      if (showHomework)
        NavigationDestination(
          icon: _tabIconSlot(
            _buildHomeworkIcon(
              context: context,
              selected: false,
              glyphSize: _materialTabGlyphSize,
            ),
          ),
          selectedIcon: _tabIconSlot(
            _buildHomeworkIcon(
              context: context,
              selected: true,
              glyphSize: _materialTabGlyphSize,
            ),
          ),
          label: 'Aufgaben',
        ),
      NavigationDestination(
        icon: _tabIconSlot(
          _buildSettingsIcon(
            context: context,
            selected: false,
            glyphSize: _materialTabGlyphSize,
          ),
        ),
        selectedIcon: _tabIconSlot(
          _buildSettingsIcon(
            context: context,
            selected: true,
            glyphSize: _materialTabGlyphSize,
          ),
        ),
        label: 'Dein Chrono',
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppHairlineDivider.horizontal(),
        NavigationBar(
          height: 56,
          selectedIndex: currentIndex,
          labelPadding: const EdgeInsets.only(top: 2),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            return const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              leadingDistribution: TextLeadingDistribution.even,
              letterSpacing: 0,
            );
          }),
          onDestinationSelected: (index) {
            _onDestinationSelected(
              context: context,
              location: location,
              index: index,
              showHomework: showHomework,
            );
          },
          destinations: destinations,
        ),
      ],
    );
  }

  void _openSearchFromTabBar() {
    AppHaptics.light();
    ref.read(calendarViewModeOverlayOpenProvider.notifier).set(isOpen: false);
    ref.read(calendarSearchOpenProvider.notifier).open();
  }

  void _dismissSearchFromTabBar(String location) {
    AppHaptics.light();
    if (location.startsWith(_calendarPath)) {
      exitCalendarSearchToCalendarTab(ref, context);
    } else {
      closeCalendarSearchMode(ref);
    }
  }

  Future<void> _openSearchFilters() async {
    HapticFeedback.heavyImpact();
    await AppModalSheet.show<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const CalendarFilterBottomSheet(
        mode: CalendarFilterBottomSheetMode.searchFilter,
      ),
    );
  }

  Widget _buildIosNavigationBar({
    required BuildContext context,
    required String location,
    required int currentIndex,
    required IosCalendarTabIconSet? tabIcons,
    required bool showHomework,
  }) {
    final searchOpen = ref.watch(calendarSearchOpenProvider);
    final searchQuery = ref.watch(calendarSearchQueryProvider);
    final searchFocused = ref.watch(calendarSearchInputFocusedProvider);
    final calendarIcon = tabIcons?.inactive;
    final todayDirection = _todayDirection(
      location: location,
      searchOpen: searchOpen,
    );

    final items = <IosGlassTabBarItem>[
      if (todayDirection != null)
        IosGlassTabBarItem(
          label: _todayLabel,
          symbol: todayDirection == _TodayDirection.backward
              ? 'arrow.backward'
              : 'arrow.forward',
        )
      else
        IosGlassTabBarItem(
          label: 'Kalender',
          symbol: 'calendar',
          image: calendarIcon,
          imageSize: DomspatzenIconMetrics.assetSizeForGlyph(
            IosCalendarTabIconsNotifier.glyphSize,
          ),
          imageScale: MediaQuery.devicePixelRatioOf(context),
        ),
      if (showHomework)
        const IosGlassTabBarItem(
          label: 'Aufgaben',
          symbol: 'text.book.closed',
          activeSymbol: 'text.book.closed.fill',
        ),
      const IosGlassTabBarItem(
        label: 'Dein Chrono',
        symbol: 'gearshape',
        activeSymbol: 'gearshape.fill',
      ),
    ];

    // UIKit positioniert die Leiste selbst (auch über der Tastatur). Hier wird
    // nur der Platz reserviert, den sie in Ruhelage einnimmt.
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final restingGap = math.max(safeBottom - 13, 10.0);
    final dimmed =
        location.startsWith(_calendarPath) &&
        ref.watch(calendarViewModeOverlayOpenProvider);

    return Padding(
      padding: EdgeInsets.only(
        bottom: math.max(restingGap - IosGlassTabBar.verticalBleed, 0),
      ),
      child: IosGlassTabBar(
        items: items,
        dimmed: dimmed,
        selectedIndex: currentIndex,
        searchActive: searchOpen,
        searchQuery: searchQuery,
        searchFocused: searchFocused,
        searchPlaceholder: 'Finde den richtigen Termin',
        onSelect: (index) {
          _onDestinationSelected(
            context: context,
            location: location,
            index: index,
            showHomework: showHomework,
          );
        },
        onSearchActivated: _openSearchFromTabBar,
        onSearchDismissed: () => _dismissSearchFromTabBar(location),
        onQueryChanged: (value) =>
            ref.read(calendarSearchQueryProvider.notifier).updateQuery(value),
        onFocusChanged: (focused) => ref
            .read(calendarSearchInputFocusedProvider.notifier)
            .update(focused),
        onFilterPressed: _openSearchFilters,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleIosCalendarIconLoad();
  }

  bool _useNativeIosTabBar() {
    return defaultTargetPlatform == TargetPlatform.iOS &&
        PlatformVersion.shouldUseNativeGlass;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final showHomework = ref.watch(guardianHomeworkTabVisibleProvider);
    final currentIndex = _tabIndexFromLocation(
      location,
      showHomework: showHomework,
    );

    if (!showHomework && location.startsWith(_homeworkPath)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.go(_calendarPath);
      });
    }

    if (_useNativeIosTabBar()) {
      final tabIcons = ref.watch(iosCalendarTabIconsProvider);
      return _buildIosNavigationBar(
        context: context,
        location: location,
        currentIndex: currentIndex,
        tabIcons: tabIcons,
        showHomework: showHomework,
      );
    }
    return _buildMaterialNavigationBar(
      context: context,
      location: location,
      currentIndex: currentIndex,
      showHomework: showHomework,
    );
  }
}

/// Richtung, in der der heutige Tag vom gewählten Kalendertag aus liegt.
enum _TodayDirection { backward, forward }
