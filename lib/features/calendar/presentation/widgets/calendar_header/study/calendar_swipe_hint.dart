import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/features/calendar/presentation/providers/calendar_swipe_hint_provider.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein Schritt des Wackelns: Ziel als Anteil der Lugweite, Dauer und Kurve.
class _HintStep {
  const _HintStep(this.peek, this.duration, this.curve);

  final double peek;
  final Duration duration;
  final Curve curve;
}

/// Verbindet `TableCalendar.onCalendarCreated` mit [CalendarSwipeHint], damit
/// der Hinweis die Seiten des Kalenders bewegen kann.
class CalendarSwipeHintLink {
  PageController? _pageController;
  VoidCallback? _onAttached;

  /// Gehört an `TableCalendar.onCalendarCreated`.
  void attach(PageController controller) {
    if (identical(controller, _pageController)) return;
    _pageController = controller;
    _onAttached?.call();
  }
}

/// Wisch-Hinweis der Studienversion für die Kalenderleiste oben.
///
/// Ist der Hinweis offen ([calendarSwipeHintPendingProvider]), wartet das
/// Widget [startDelay], nachdem der Kalender sichtbar geworden ist (Zeit, das
/// Handy zu übergeben), und schiebt die Seiten dann [duration] lang kurz nach
/// rechts und links, sodass die Nachbarwoche hereinlugt.
///
/// Eine Berührung bricht das Wackeln sofort ab: Die Seitenansicht hält an
/// und rastet wie nach jeder Geste auf der nächsten Seite ein. Wer schon vor
/// dem Start selbst wischt, braucht den Hinweis nicht mehr.
class CalendarSwipeHint extends ConsumerStatefulWidget {
  const CalendarSwipeHint({super.key, required this.link, required this.child});

  /// Liefert die Seitensteuerung des Kalenders in [child].
  final CalendarSwipeHintLink link;

  /// Der Kalender, dessen `onCalendarCreated` an [link] hängt.
  final Widget child;

  /// Wartezeit, nachdem der Kalender sichtbar ist.
  static const Duration startDelay = Duration(seconds: 2);

  /// Gesamtdauer des Wackelns.
  static const Duration duration = Duration(seconds: 1);

  /// Wie weit die Nachbarseite hereinlugt, als Anteil der Breite.
  static const double peekFraction = 0.18;

  static const List<_HintStep> _steps = [
    _HintStep(1, Duration(milliseconds: 280), Curves.easeOutCubic),
    _HintStep(-0.7, Duration(milliseconds: 420), Curves.easeInOutCubic),
    _HintStep(0, Duration(milliseconds: 300), Curves.easeOutBack),
  ];

  @override
  ConsumerState<CalendarSwipeHint> createState() => _CalendarSwipeHintState();
}

class _CalendarSwipeHintState extends ConsumerState<CalendarSwipeHint> {
  Timer? _delay;
  int _run = 0;
  bool _running = false;
  double? _startPixels;
  int _activePointers = 0;
  bool _visible = false;
  bool _reduceMotion = false;

  PageController? get _controller => widget.link._pageController;

  @override
  void initState() {
    super.initState();
    widget.link._onAttached = _onAttached;
  }

  @override
  void didUpdateWidget(covariant CalendarSwipeHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.link, widget.link)) return;
    if (oldWidget.link._onAttached == _onAttached) {
      oldWidget.link._onAttached = null;
    }
    widget.link._onAttached = _onAttached;
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    _visible =
        TickerMode.valuesOf(context).enabled && (route?.isCurrent ?? true);
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void dispose() {
    if (widget.link._onAttached == _onAttached) {
      widget.link._onAttached = null;
    }
    _delay?.cancel();
    _run++;
    super.dispose();
  }

  bool get _pending =>
      ref.read(calendarSwipeHintPendingProvider).asData?.value ?? false;

  /// Startet, verschiebt oder beendet die Wartezeit je nach Zustand.
  void _sync() {
    if (_running) {
      if (!_visible) _stop(settle: true);
      return;
    }
    final ready =
        _visible &&
        !_reduceMotion &&
        _pending &&
        _activePointers == 0 &&
        _controller != null;
    if (!ready) {
      _delay?.cancel();
      _delay = null;
      return;
    }
    _delay ??= Timer(CalendarSwipeHint.startDelay, _start);
  }

  /// Neuer Kalender (neue Seitensteuerung): laufendes Wackeln endet, die
  /// Wartezeit richtet sich nach dem neuen Kalender.
  void _onAttached() {
    if (_running) _stop(settle: false);
    _sync();
  }

  /// Ob der Kalender wirklich oben liegt und nicht von einem Sheet, Dialog
  /// oder Overlay verdeckt ist (die können auf einem anderen Navigator
  /// liegen als der Kalender).
  bool _isUncovered() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      result,
      center,
      View.of(context).viewId,
    );
    return result.path.any((entry) => identical(entry.target, box));
  }

  /// Verdeckt: kurz nachsehen, bis der Kalender frei ist, und ab dann die
  /// volle Wartezeit laufen lassen.
  void _pollUntilUncovered() {
    _delay = Timer(const Duration(milliseconds: 250), () {
      _delay = null;
      if (!mounted) return;
      if (_isUncovered()) {
        _sync();
      } else {
        _pollUntilUncovered();
      }
    });
  }

  Future<void> _start() async {
    _delay = null;
    final controller = _controller;
    if (!mounted ||
        controller == null ||
        !_visible ||
        _reduceMotion ||
        !_pending ||
        _activePointers > 0) {
      return;
    }
    final position = controller.positions.length == 1
        ? controller.position
        : null;
    if (position == null ||
        !position.hasContentDimensions ||
        !position.hasViewportDimension) {
      // Noch nicht bereit: erneut die volle Zeit warten.
      _sync();
      return;
    }
    if (!_isUncovered()) {
      _pollUntilUncovered();
      return;
    }
    final start = position.pixels;
    final peek = position.viewportDimension * CalendarSwipeHint.peekFraction;
    final run = ++_run;
    _running = true;
    _startPixels = start;
    // Einmal gestartet gilt der Hinweis als gezeigt.
    unawaited(ref.read(calendarSwipeHintPendingProvider.notifier).markDone());

    for (final step in CalendarSwipeHint._steps) {
      if (run != _run ||
          !identical(_controller, controller) ||
          !position.hasPixels) {
        break;
      }
      await position.animateTo(
        start + step.peek * peek,
        duration: step.duration,
        curve: step.curve,
      );
    }
    if (run == _run) {
      _running = false;
      _startPixels = null;
    }
  }

  /// Bricht das Wackeln ab. Mit [settle] springt die Seite zurück (Kalender
  /// nicht mehr sichtbar); sonst übernimmt die Berührung die Seitenansicht.
  void _stop({required bool settle}) {
    _run++;
    _running = false;
    final start = _startPixels;
    _startPixels = null;
    final controller = _controller;
    if (!settle || start == null || controller == null) return;
    // Nicht mitten im Build scrollen: erst nach dem Frame zurückspringen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.positions.length == 1) {
        controller.position.jumpTo(start);
      }
    });
  }

  void _onPointerDown(PointerDownEvent event) {
    _activePointers++;
    if (_running) {
      _stop(settle: false);
    } else {
      _sync();
    }
  }

  void _onPointerEnd(PointerEvent event) {
    _activePointers = math.max(0, _activePointers - 1);
    _sync();
  }

  bool _onScrollStart(ScrollStartNotification notification) {
    if (notification.dragDetails != null &&
        notification.metrics.axis == Axis.horizontal) {
      unawaited(ref.read(calendarSwipeHintPendingProvider.notifier).markDone());
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<bool>>(
      calendarSwipeHintPendingProvider,
      (_, _) => _sync(),
    );
    return Listener(
      // Auch Berührungen neben den Tageszellen zählen; für die Prüfung, ob
      // der Kalender verdeckt ist, nimmt der Listener selbst am Hit-Test teil.
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: NotificationListener<ScrollStartNotification>(
        onNotification: _onScrollStart,
        child: widget.child,
      ),
    );
  }
}
