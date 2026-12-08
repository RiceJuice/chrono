import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_week_layout_tokens.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/search/calendar_search_entrance_transition.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/search/calendar_search_layer.dart';
import 'package:chronoapp/features/login/presentation/widgets/guardian_link_pending_banner.dart';
import 'package:chronoapp/features/settings/presentation/widgets/guardian_calendar_filter_sync.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'calendar_search_bottom_bar.dart';
import 'ios_calendar_tab_icons_provider.dart';
import 'main_navigation_bar.dart';

/// Höhe der Tab-Leiste in [MainNavigationBar] (ohne System-Safe-Area).
const double kMainShellNavigationBarHeight = 56;

/// Unterer Inhaltsabstand in Shell-Branches — [extendBody] überlappt die Bar.
double mainShellBottomContentInset(BuildContext context) {
  return MediaQuery.paddingOf(context).bottom + kMainShellNavigationBarHeight;
}

/// `true`, solange das Such-Overlay der Shell (inkl. Ein-/Ausblendanimation)
/// über den Tab-Inhalten liegt.
///
/// Native iOS-Platform-Views (zum Beispiel `CNButton`) lassen sich von
/// Flutter-Inhalten nicht zuverlässig überdecken; ihre Glass-Ränder scheinen
/// sonst durch das Overlay. Betroffene Widgets zeigen in dieser Zeit ihre
/// Flutter-Variante.
final mainShellSearchOverlayVisibleProvider =
    NotifierProvider<MainShellSearchOverlayVisible, bool>(
      MainShellSearchOverlayVisible.new,
    );

class MainShellSearchOverlayVisible extends Notifier<bool> {
  @override
  bool build() => false;

  void set({required bool visible}) => state = visible;
}

/// Persistentes Gerüst für die Hauptbereiche (Kalender, Hausaufgaben, Einstellungen).
class MainShellScaffold extends ConsumerStatefulWidget {
  const MainShellScaffold({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MainShellScaffold> createState() => _MainShellScaffoldState();
}

class _MainShellScaffoldState extends ConsumerState<MainShellScaffold>
    with SingleTickerProviderStateMixin {
  static const int _calendarBranchIndex = 0;

  final CNTabBarSearchController _searchController = CNTabBarSearchController();
  bool _modalOpen = false;
  bool _searchOverlayMounted = false;
  late final AnimationController _searchEntranceController;
  late final Animation<double> _searchEntranceAnimation;

  bool get _useNativeIosTabBar =>
      defaultTargetPlatform == TargetPlatform.iOS &&
      PlatformVersion.shouldUseNativeGlass;

  bool get _useShellCalendarSearch =>
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _searchEntranceController = AnimationController(
      vsync: this,
      duration: CalendarSearchEntranceTransition.duration,
      reverseDuration: CalendarSearchEntranceTransition.reverseDuration,
    );
    _searchEntranceAnimation = CurvedAnimation(
      parent: _searchEntranceController,
      curve: CalendarSearchEntranceTransition.curve,
      reverseCurve: CalendarSearchEntranceTransition.reverseCurve,
    );
    AppModalSheetTracker.depth.addListener(_onModalDepthChanged);
    _modalOpen = AppModalSheetTracker.depth.value > 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_useNativeIosTabBar) return;
      ref.read(iosCalendarTabIconsProvider.notifier).ensureLoaded(context);
    });
  }

  @override
  void dispose() {
    AppModalSheetTracker.depth.removeListener(_onModalDepthChanged);
    _searchEntranceController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchOpenChanged(bool? previous, bool next) {
    if (!_useShellCalendarSearch) return;

    if (next) {
      if (!_searchOverlayMounted) {
        setState(() => _searchOverlayMounted = true);
        ref
            .read(mainShellSearchOverlayVisibleProvider.notifier)
            .set(visible: true);
      }
      _searchEntranceController.forward(from: 0);
      return;
    }

    if (previous != true) return;

    _searchEntranceController.reverse().whenComplete(() {
      if (!mounted) return;
      if (!ref.read(calendarSearchOpenProvider)) {
        setState(() => _searchOverlayMounted = false);
        ref
            .read(mainShellSearchOverlayVisibleProvider.notifier)
            .set(visible: false);
      }
    });
  }

  void _onModalDepthChanged() {
    final open = AppModalSheetTracker.depth.value > 0;
    if (open != _modalOpen && mounted) {
      setState(() => _modalOpen = open);
    }
  }

  void _closeSearch() {
    closeCalendarSearchMode(ref, searchController: _searchController);
  }

  @override
  Widget build(BuildContext context) {
    final isCalendarBranch =
        widget.navigationShell.currentIndex == _calendarBranchIndex;
    if (_useShellCalendarSearch) {
      ref.listen(calendarSearchOpenProvider, _onSearchOpenChanged);
    }
    final hideNavBar =
        isCalendarBranch && calendarUsePhoneLandscapeChrome(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shellSearchActive = _useShellCalendarSearch && _searchOverlayMounted;

    return GuardianCalendarFilterSync(
      child: Scaffold(
        extendBody: true,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (shellSearchActive)
              CalendarSearchEntranceTransition.backdrop(
                animation: _searchEntranceAnimation,
                reduceMotion: reduceMotion,
                child: widget.navigationShell,
              )
            else
              widget.navigationShell,
            if (shellSearchActive)
              CalendarSearchEntranceTransition.layer(
                animation: _searchEntranceAnimation,
                reduceMotion: reduceMotion,
                child: CalendarSearchLayer(
                  onClose: _closeSearch,
                  entranceAnimation: _searchEntranceAnimation,
                ),
              ),
            if (shellSearchActive && hideNavBar)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: CalendarSearchBottomBar(onClose: _closeSearch),
              ),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: GuardianLinkPendingBanner(),
            ),
          ],
        ),
        bottomNavigationBar: hideNavBar
            ? null
            : _NavBarWithOverlay(
                isCalendarBranch: isCalendarBranch,
                searchBarVisible: shellSearchActive,
                searchController: _searchController,
                modalOpen: _modalOpen,
                useNativeIosTabBar: _useNativeIosTabBar,
                onSearchClose: _closeSearch,
              ),
      ),
    );
  }
}

class _NavBarWithOverlay extends ConsumerWidget {
  const _NavBarWithOverlay({
    required this.isCalendarBranch,
    required this.searchBarVisible,
    required this.searchController,
    required this.modalOpen,
    required this.useNativeIosTabBar,
    required this.onSearchClose,
  });

  final bool isCalendarBranch;
  final bool searchBarVisible;
  final CNTabBarSearchController searchController;
  final bool modalOpen;
  final bool useNativeIosTabBar;
  final VoidCallback onSearchClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overlayOpen =
        isCalendarBranch && ref.watch(calendarViewModeOverlayOpenProvider);
    final scrimAlpha = defaultTargetPlatform == TargetPlatform.iOS
        ? 0.12
        : 0.18;

    // iOS 26+: Die native Liquid-Glass-Tab-Bar morpht selbst in die
    // Suchleiste. Sonst ersetzt CalendarSearchBottomBar die Tab-Bar.
    final Widget bar = searchBarVisible && !useNativeIosTabBar
        ? CalendarSearchBottomBar(onClose: onSearchClose)
        : const MainNavigationBar();

    final navBar = (!modalOpen || !useNativeIosTabBar)
        ? bar
        : IndexedStack(
            index: 0,
            sizing: StackFit.passthrough,
            children: [const SizedBox.shrink(), bar],
          );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        navBar,
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !overlayOpen,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              opacity: overlayOpen ? 1 : 0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => ref
                    .read(calendarViewModeOverlayOpenProvider.notifier)
                    .set(isOpen: false),
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: scrimAlpha),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
