import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_handle.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_navigation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

/// Studienmodus R01a-C: Strich-Karussell neben dem Griff.
///
/// Fünf Slots `[−2] [−1] [Griff] [+1] [+2]`. Jeder Strich steht für einen
/// Monat (Monatsformat) bzw. eine Woche (Wochenformat). Tippen springt dorthin,
/// horizontales Wischen auf der Reihe wechselt um eins. Vertikales Ziehen
/// gehört nur dem Griff (mittlerer Slot); die äußeren Striche lösen es nicht
/// aus. Beim Seitenwechsel gleitet die Reihe animiert um einen Slot weiter,
/// der Griff bleibt mittig stehen.
class CalendarHandlePills extends StatefulWidget {
  const CalendarHandlePills({
    super.key,
    required this.focusedDay,
    required this.weekFormat,
    required this.isHandlePressed,
    required this.onNavigate,
    this.onHandleTapDown,
    this.onHandleTapUp,
    this.onHandleTapCancel,
  });

  final DateTime focusedDay;
  final bool weekFormat;
  final bool isHandlePressed;

  /// Wechsel um [offset] Seiten (−2 … 2).
  final ValueChanged<int> onNavigate;
  final GestureTapDownCallback? onHandleTapDown;
  final GestureTapUpCallback? onHandleTapUp;
  final GestureTapCancelCallback? onHandleTapCancel;

  static const double slotWidth = 44;
  static const double handleSlotWidth = 56;
  static const double slotHeight = 44;
  static const double totalWidth = slotWidth * 4 + handleSlotWidth;
  static const double strokeHeight = 5;

  /// Animationsdauer und Kurve wie die Header-Überblendung.
  static const Duration slideDuration = Duration(milliseconds: 180);
  static const Curve slideCurve = Cubic(0.2, 0.8, 0.2, 1);

  /// Strichbreite nach Abstand zum Griff (1 = Nachbar, 2 = übernächster).
  static double strokeWidthFor(double distance) {
    final d = distance.abs();
    if (d <= 1) return 24 * d; // läuft in den Griff hinein
    if (d <= 2) return 24 + (14 - 24) * (d - 1);
    if (d <= 3) return 14 * (3 - d);
    return 0;
  }

  /// Deckkraft nach Abstand; ±1 so gewählt, dass 3:1 Kontrast erreicht wird.
  static double strokeOpacityFor(double distance, {required bool isDark}) {
    final near = isDark ? 0.35 : 0.45;
    const far = 0.20;
    final d = distance.abs();
    if (d <= 1) return near * d;
    if (d <= 2) return near + (far - near) * (d - 1);
    if (d <= 3) return far * (3 - d);
    return 0;
  }

  /// Mittelpunkt des Slots [slot] (−2 … 2) relativ zur Reihenmitte.
  static double slotCenter(double slot) {
    final s = slot.abs();
    final sign = slot.sign;
    if (s <= 1) {
      return sign * s * (handleSlotWidth / 2 + slotWidth / 2);
    }
    return sign *
        (handleSlotWidth / 2 + slotWidth / 2 + (s - 1) * slotWidth);
  }

  @override
  State<CalendarHandlePills> createState() => _CalendarHandlePillsState();
}

class _CalendarHandlePillsState extends State<CalendarHandlePills>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: CalendarHandlePills.slideDuration,
    value: 1,
  );

  /// Abstand (in Slots), aus dem die Reihe gerade zur Ruhe gleitet.
  double _slideFrom = 0;

  @override
  void didUpdateWidget(covariant CalendarHandlePills oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.weekFormat != widget.weekFormat) {
      _slide.value = 1;
      return;
    }
    final before = calendarPageIndex(
      oldWidget.focusedDay,
      weekFormat: widget.weekFormat,
    );
    final after = calendarPageIndex(
      widget.focusedDay,
      weekFormat: widget.weekFormat,
    );
    final delta = after - before;
    if (delta == 0) return;
    if (delta.abs() > 2) {
      _slide.value = 1;
      return;
    }
    // Die Striche stehen zunächst an ihrer alten Stelle und gleiten dann
    // um [delta] Slots weiter.
    _slideFrom = delta.toDouble();
    _slide.forward(from: 0);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  String _semanticLabel(int offset) {
    final start = calendarPageStart(
      widget.focusedDay,
      weekFormat: widget.weekFormat,
      offset: offset,
    );
    if (widget.weekFormat) {
      return 'Zur Woche ${isoWeekNumber(start)} wechseln';
    }
    return 'Zum ${DateFormat.MMMM('de').format(start)} wechseln';
  }

  bool _inRange(int offset) => isCalendarPageInRange(
    widget.focusedDay,
    weekFormat: widget.weekFormat,
    offset: offset,
  );

  void _onHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 50) return;
    final offset = velocity < 0 ? 1 : -1;
    if (_inRange(offset)) widget.onNavigate(offset);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: _onHorizontalDragEnd,
        child: SizedBox(
          width: CalendarHandlePills.totalWidth,
          height: CalendarHandlePills.slotHeight,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _slide,
                    builder: (context, _) => CustomPaint(
                      painter: _StrokesPainter(
                        shift:
                            _slideFrom *
                            (1 -
                                CalendarHandlePills.slideCurve.transform(
                                  _slide.value,
                                )),
                        color: Theme.of(context).colorScheme.onSurface,
                        isDark: Theme.of(context).brightness == Brightness.dark,
                        isVisible: _inRange,
                        pageIndex: calendarPageIndex(
                          widget.focusedDay,
                          weekFormat: widget.weekFormat,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  _tapSlot(-2),
                  _tapSlot(-1),
                  _handleSlot(),
                  _tapSlot(1),
                  _tapSlot(2),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _handleSlot() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onHandleTapDown,
      onTapUp: widget.onHandleTapUp,
      onTapCancel: widget.onHandleTapCancel,
      child: SizedBox(
        width: CalendarHandlePills.handleSlotWidth,
        height: CalendarHandlePills.slotHeight,
        child: Center(
          child: CalendarHandlePill(isPressed: widget.isHandlePressed),
        ),
      ),
    );
  }

  Widget _tapSlot(int offset) {
    const size = SizedBox(
      width: CalendarHandlePills.slotWidth,
      height: CalendarHandlePills.slotHeight,
    );
    if (!_inRange(offset)) return size;
    return Semantics(
      button: true,
      label: _semanticLabel(offset),
      excludeSemantics: true,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (r) => r.onTap = () => widget.onNavigate(offset),
              ),
          // Vertikales Ziehen auf äußeren Strichen bewusst ohne Wirkung,
          // damit es nicht beim Kalenderkopf (Monat ↔ Woche) ankommt.
          VerticalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                VerticalDragGestureRecognizer
              >(
                VerticalDragGestureRecognizer.new,
                (r) => r.onUpdate = (_) {},
              ),
        },
        child: size,
      ),
    );
  }
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter({
    required this.shift,
    required this.color,
    required this.isDark,
    required this.isVisible,
    required this.pageIndex,
  });

  /// Aktuelle Seite; ändert sich die Seite, kann sich die Sichtbarkeit am
  /// Rand des Kalenderbereichs ändern.
  final int pageIndex;

  /// Restliche Verschiebung in Slots (0 = Ruhelage).
  final double shift;
  final Color color;
  final bool isDark;
  final bool Function(int offset) isVisible;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    for (var offset = -3; offset <= 3; offset++) {
      if (offset == 0) continue;
      if (!isVisible(offset)) continue;
      final position = offset + shift;
      final width = CalendarHandlePills.strokeWidthFor(position);
      final opacity = CalendarHandlePills.strokeOpacityFor(
        position,
        isDark: isDark,
      );
      if (width <= 0.5 || opacity <= 0.01) continue;
      final x = centerX + CalendarHandlePills.slotCenter(position);
      final rect = Rect.fromCenter(
        center: Offset(x, centerY),
        width: width,
        height: CalendarHandlePills.strokeHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(999)),
        Paint()..color = color.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StrokesPainter old) =>
      old.shift != shift ||
      old.color != color ||
      old.isDark != isDark ||
      old.pageIndex != pageIndex;
}
