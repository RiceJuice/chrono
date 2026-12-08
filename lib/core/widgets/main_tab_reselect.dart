import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hauptbereiche der Tab-Leiste.
enum MainTab { calendar, homework, settings }

/// Ein erneutes Antippen des bereits aktiven Tabs in der Tab-Leiste.
///
/// [sequence] steigt bei jedem Antippen, damit auch wiederholte Taps auf
/// denselben Tab als neues Ereignis erkannt werden.
@immutable
class MainTabReselectEvent {
  const MainTabReselectEvent({required this.tab, required this.sequence});

  final MainTab tab;
  final int sequence;
}

final mainTabReselectProvider =
    NotifierProvider<MainTabReselectNotifier, MainTabReselectEvent?>(
      MainTabReselectNotifier.new,
    );

class MainTabReselectNotifier extends Notifier<MainTabReselectEvent?> {
  int _sequence = 0;

  @override
  MainTabReselectEvent? build() => null;

  void reselect(MainTab tab) {
    _sequence++;
    state = MainTabReselectEvent(tab: tab, sequence: _sequence);
  }
}

/// Führt einen Tab zurück auf seine Startansicht: offene Unterseiten im
/// Navigator des Tabs werden geschlossen, sonst scrollt [scrollController]
/// (oder der primäre Scroll-Controller) animiert an den Anfang.
void resetMainTabToRoot(
  BuildContext context, {
  ScrollController? scrollController,
}) {
  final navigator = Navigator.maybeOf(context);
  if (navigator != null && navigator.canPop()) {
    navigator.popUntil((route) => route.isFirst);
    return;
  }

  final controller =
      scrollController ?? PrimaryScrollController.maybeOf(context);
  if (controller == null || !controller.hasClients) return;
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  for (final position in controller.positions) {
    if (position.pixels <= position.minScrollExtent) continue;
    if (reduceMotion) {
      position.jumpTo(position.minScrollExtent);
    } else {
      position.animateTo(
        position.minScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }
}
