import 'package:flutter/material.dart';

import '../event_form_style.dart';

/// Datum-/Uhrzeit-Schaltflaeche wie in der Apple-Kalender-App.
///
/// Graue Fuellung; ist der zugehoerige Picker offen, wird der Text in der
/// Akzentfarbe dargestellt.
class EventPickerPill extends StatelessWidget {
  const EventPickerPill({
    super.key,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isActive;

  static const double _radius = 8;

  @override
  Widget build(BuildContext context) {
    final fg = isActive ? eventFormTint(context) : eventFormLabel(context);

    return Semantics(
      button: true,
      selected: isActive,
      child: Material(
        color: eventFormFill(context),
        borderRadius: BorderRadius.circular(_radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashFactory: eventFormUsesCupertino(context)
              ? NoSplash.splashFactory
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 160),
              style: eventFormBodyStyle(context).copyWith(
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: Text(label, maxLines: 1),
            ),
          ),
        ),
      ),
    );
  }
}
