import 'package:flutter/material.dart';

/// Der Strich des Kalendergriffs inkl. Press-Animation.
///
/// Steht in der Griffzeile zwischen den Nachbarmonaten
/// (`CalendarHandleLabels`); vertikales Ziehen am Kalenderkopf wechselt
/// zwischen Monat, zwei Wochen und Woche.
class CalendarHandleGrip extends StatelessWidget {
  const CalendarHandleGrip({super.key, required this.isPressed});

  final bool isPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: isPressed ? 42 : 36,
      height: 5,
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.onSurface.withValues(alpha: isPressed ? 1 : 0.6),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}
