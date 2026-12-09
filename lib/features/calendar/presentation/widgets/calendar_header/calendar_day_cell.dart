import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/presentation/theme/calendar_presentation_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_markers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_week_layout_tokens.dart';
import 'package:flutter/material.dart';

/// Größte Schriftskalierung der Tageszahl: Darüber würde die Zahl in die
/// Punkte darunter laufen, weil die Zeilenhöhe des Rasters fest ist.
const double kCalendarDayNumberMaxTextScale = 1.3;

/// Punkte unter der Tageszahl, Mitte [kCalendarDayMarkerCenterFromBottom]
/// über dem unteren Zellrand, horizontal zentriert.
///
/// Muss direkt in einem [Stack] liegen, der die ganze Tageszelle füllt.
class CalendarDayMarkerDots extends StatelessWidget {
  const CalendarDayMarkerDots({
    required this.marker,
    required this.colorResolver,
    this.onSelection = false,
    super.key,
  });

  final CalendarDayMarkerData? marker;
  final CalendarMarkerColorResolver colorResolver;

  /// Punkte liegen auf der Auswahl-Fläche: ein schmaler weißer Ring hält
  /// sie sichtbar, auch wenn ihre Farbe der Fläche gleicht (Chor-Beige auf
  /// der Auswahl). Ohne Termine steht dort ein Platzhalter-Punkt
  /// in der Hintergrundfarbe des Kalenderkopfs.
  final bool onSelection;

  @override
  Widget build(BuildContext context) {
    final selectionDot = CalendarPresentationTheme.selectedDayDotColor(context);
    var colors = calendarDayMarkerDotColors(marker, colorResolver);
    var ringColor = onSelection ? selectionDot : null;
    if (colors.isEmpty) {
      if (!onSelection) return const SizedBox.shrink();
      colors = [CalendarPresentationTheme.selectedDayEmptyDotColor(context)];
      ringColor = null;
    }
    final label = marker?.multiDay?.semanticsLabel;

    return Positioned(
      left: 0,
      right: 0,
      bottom:
          kCalendarDayMarkerCenterFromBottom -
          kCalendarDayMarkerDotDiameter / 2,
      height: kCalendarDayMarkerDotDiameter,
      child: Semantics(
        label: label,
        container: label != null,
        child: CustomPaint(
          painter: _CalendarDayDotsPainter(colors, ringColor: ringColor),
        ),
      ),
    );
  }
}

class _CalendarDayDotsPainter extends CustomPainter {
  _CalendarDayDotsPainter(this.colors, {this.ringColor});

  final List<Color> colors;
  final Color? ringColor;

  static const double _ringWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    const d = kCalendarDayMarkerDotDiameter;
    final total =
        colors.length * d + (colors.length - 1) * kCalendarDayMarkerDotSpacing;
    var x = (size.width - total) / 2 + d / 2;
    final y = size.height / 2;
    final paint = Paint()..isAntiAlias = true;
    final ring = ringColor;
    for (final color in colors) {
      if (ring != null) {
        paint.color = ring;
        canvas.drawCircle(Offset(x, y), d / 2 + _ringWidth, paint);
      }
      paint.color = color;
      canvas.drawCircle(Offset(x, y), d / 2, paint);
      x += d + kCalendarDayMarkerDotSpacing;
    }
  }

  @override
  bool shouldRepaint(_CalendarDayDotsPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor ||
      !_sameColors(oldDelegate.colors, colors);

  static bool _sameColors(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Linie eines mehrtägigen Termins durch die Tageszelle, auf Höhe der
/// Punktmitte. Sie endet [kCalendarDayMarkerLineGap] vor dem Punkt; zum
/// Nachbartag läuft sie bis an den Zellrand und um [bleed] darüber hinaus
/// (Zellabstand im Wochenkopf), damit sie mit der Linie der Nachbarzelle
/// verschmilzt.
///
/// Liegt unter den Zellinhalten (Auswahl, Tageszahl, Punkte).
class CalendarMultiDayConnector extends StatelessWidget {
  const CalendarMultiDayConnector({
    required this.marker,
    required this.colorResolver,
    this.bleed = 0,
    super.key,
  });

  final CalendarMultiDayMarker marker;
  final CalendarMarkerColorResolver colorResolver;
  final double bleed;

  @override
  Widget build(BuildContext context) {
    if (!marker.connectsBefore && !marker.connectsAfter) {
      return const SizedBox.shrink();
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: CustomPaint(
            painter: _CalendarMultiDayLinePainter(
              color: colorResolver.colorFor(marker.tone),
              left: marker.connectsBefore,
              right: marker.connectsAfter,
              bleed: bleed,
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarMultiDayLinePainter extends CustomPainter {
  _CalendarMultiDayLinePainter({
    required this.color,
    required this.left,
    required this.right,
    required this.bleed,
  });

  final Color color;
  final bool left;
  final bool right;
  final double bleed;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height - kCalendarDayMarkerCenterFromBottom;
    const half = kCalendarDayMarkerLineThickness / 2;
    const inset = kCalendarDayMarkerDotDiameter / 2 + kCalendarDayMarkerLineGap;
    // Halber Pixel Überstand je Seite: Zellbreiten sind gebrochene Werte,
    // ohne Überlappung entstünde an der Zellgrenze eine Kantenglättungsfuge.
    const seam = 0.5;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    if (left) {
      canvas.drawRect(
        Rect.fromLTRB(-bleed - seam, cy - half, cx - inset, cy + half),
        paint,
      );
    }
    if (right) {
      canvas.drawRect(
        Rect.fromLTRB(
          cx + inset,
          cy - half,
          size.width + bleed + seam,
          cy + half,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CalendarMultiDayLinePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.left != left ||
      oldDelegate.right != right ||
      oldDelegate.bleed != bleed;
}

class _CalendarDayNumberText extends StatelessWidget {
  const _CalendarDayNumberText({required this.day, required this.color});

  final DateTime day;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: kCalendarDayNumberMaxTextScale,
      child: Text(
        '${day.day}',
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Normale Tageszahl mit Punkten (Monatsraster, mobiler Wochenkopf).
class CalendarDayNumberCell extends StatelessWidget {
  const CalendarDayNumberCell({
    required this.day,
    required this.colorResolver,
    this.marker,
    this.dayNumberColor,
    this.isToday = false,
    this.onSelection = false,
    super.key,
  });

  final DateTime day;
  final CalendarDayMarkerData? marker;
  final CalendarMarkerColorResolver colorResolver;
  final Color? dayNumberColor;
  final bool isToday;

  /// Zelle liegt unter der gleitenden Auswahl-Pille (Wochenkopf).
  final bool onSelection;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final todayAccent = CalendarPresentationTheme.todayAccentColor(context);

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Center(
          child: _CalendarDayNumberText(
            day: day,
            color: dayNumberColor ?? (isToday ? todayAccent : scheme.onSurface),
          ),
        ),
        CalendarDayMarkerDots(
          marker: marker,
          colorResolver: colorResolver,
          onSelection: onSelection,
        ),
      ],
    );
  }
}

/// Primäre Auswahl-Pille — ein Layout für [CustomTableCalendar] und
/// [CalendarSlidingDaySelectionLayer].
class CalendarSelectedDayIndicatorShell extends StatelessWidget {
  const CalendarSelectedDayIndicatorShell({
    required this.child,
    this.backgroundColor,
    super.key,
  });

  final Widget child;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Transform.translate(
        offset: const Offset(0, kCalendarSelectedDayContainerOffsetY),
        child: SizedBox.square(
          dimension: kCalendarSelectedDayBoxSize,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Transform.translate(
                  offset: const Offset(0, kCalendarSelectedDayFillOffsetY),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: backgroundColor ?? scheme.primary,
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
              Positioned.fill(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ausgewählter Tag — identisch zu [CustomTableCalendar] `selectedBuilder`.
///
/// Die Punkte liegen an derselben Stelle wie in [CalendarDayNumberCell], damit
/// die Linie eines mehrtägigen Termins auch am ausgewählten Tag auf der
/// Punktmitte endet.
class CalendarSelectedDayCell extends StatelessWidget {
  const CalendarSelectedDayCell({
    required this.day,
    required this.colorResolver,
    this.marker,
    this.dayNumberColor,
    super.key,
  });

  final DateTime day;
  final CalendarDayMarkerData? marker;
  final CalendarMarkerColorResolver colorResolver;
  final Color? dayNumberColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final todayAccent = CalendarPresentationTheme.todayAccentColor(context);
    final isToday = AppDateTime.isTodayLocal(day);

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        CalendarSelectedDayIndicatorShell(
          child: Center(
            child: _CalendarDayNumberText(
              day: day,
              color:
                  dayNumberColor ?? (isToday ? todayAccent : scheme.onPrimary),
            ),
          ),
        ),
        CalendarDayMarkerDots(
          marker: marker,
          colorResolver: colorResolver,
          onSelection: true,
        ),
      ],
    );
  }
}
