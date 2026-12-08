import 'package:chronoapp/core/time/app_clock.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Baut bei einer Änderung der Studienzeit die ganze Oberfläche darunter neu
/// auf, ohne Zustand zu verlieren (Studienversion R00b).
///
/// Viele Widgets lesen „heute“ oder „jetzt“ beim Aufbau über die
/// Standardwerte von `AppDateTime`. Damit sie die neue Zeit sofort zeigen,
/// markiert dieser Scope jedes Element darunter als neu aufzubauen. Offene
/// Seiten, Blätter und Scrollpositionen bleiben erhalten.
class AppClockRebuildScope extends ConsumerStatefulWidget {
  const AppClockRebuildScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppClockRebuildScope> createState() =>
      _AppClockRebuildScopeState();
}

class _AppClockRebuildScopeState extends ConsumerState<AppClockRebuildScope> {
  @override
  void initState() {
    super.initState();
    ref.listenManual<Duration>(appClockProvider, (previous, next) {
      if (previous != next) _rebuildSubtree();
    });
  }

  void _rebuildSubtree() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => _rebuildSubtree());
      return;
    }
    if (!mounted) return;
    void markNeedsBuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(markNeedsBuild);
    }

    (context as Element).visitChildren(markNeedsBuild);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
