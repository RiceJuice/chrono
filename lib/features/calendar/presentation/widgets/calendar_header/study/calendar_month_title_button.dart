import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

/// Studienversion R01a-A: Monatsname mit Symbol `expand_more` als eine Tippfläche.
///
/// Die Schriftgröße richtet sich nach der verfügbaren Breite: die größte Größe
/// zwischen [minFontSize] und der Titelgröße, bei der der längste deutsche
/// Monatsname samt Symbol passt. Sie ist für alle Monate gleich.
class CalendarMonthTitleButton extends StatelessWidget {
  const CalendarMonthTitleButton({
    super.key,
    required this.monthName,
    required this.isOpen,
    required this.onPressed,
    required this.baseStyle,
    required this.transitionBuilder,
  });

  final String monthName;
  final bool isOpen;
  final VoidCallback onPressed;
  final TextStyle? baseStyle;

  /// Überblendung des Titels wie bisher (Header-Morph).
  final Widget Function(Widget child) transitionBuilder;

  static const double minFontSize = 16;
  static const double iconSize = 18;
  static const double iconGap = 2;
  static const double horizontalPadding = 4;

  static final List<String> _germanMonthNames = [
    for (var m = 1; m <= 12; m++)
      DateFormat.MMMM('de').format(DateTime(2026, m)),
  ];

  /// Größte Schriftgröße, bei der der längste Monatsname samt Symbol passt.
  static double resolveFontSize({
    required double availableWidth,
    required TextStyle baseStyle,
    required TextScaler textScaler,
  }) {
    final maxFontSize = baseStyle.fontSize ?? 32;
    final reserved = iconSize + iconGap + horizontalPadding * 2;

    double widestAt(double fontSize) {
      var widest = 0.0;
      for (final name in _germanMonthNames) {
        final painter = TextPainter(
          text: TextSpan(
            text: name,
            style: baseStyle.copyWith(fontSize: fontSize),
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
      return widest;
    }

    for (var size = maxFontSize; size > minFontSize; size -= 1) {
      if (widestAt(size) + reserved <= availableWidth) return size;
    }
    return minFontSize;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = baseStyle ?? theme.textTheme.headlineLarge!;
    final iconColor = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = constraints.hasBoundedWidth
            ? resolveFontSize(
                availableWidth: constraints.maxWidth,
                baseStyle: style,
                textScaler: MediaQuery.textScalerOf(context),
              )
            : style.fontSize;
        final effectiveStyle = style.copyWith(fontSize: fontSize);

        return Semantics(
          button: true,
          expanded: isOpen,
          label: 'Monat wählen, $monthName',
          excludeSemantics: true,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      transitionBuilder(
                        Text(
                          monthName,
                          key: ValueKey<String>(monthName),
                          maxLines: 1,
                          softWrap: false,
                          style: effectiveStyle,
                        ),
                      ),
                      const SizedBox(width: iconGap),
                      AnimatedRotation(
                        turns: isOpen ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.expand_more,
                          size: iconSize,
                          color: iconColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
