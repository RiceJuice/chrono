import 'package:chronoapp/core/widgets/app_custom_color_swatch.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/accent_picker_colors.dart';
import 'package:flutter/material.dart';

class CalendarAccentPicker extends StatelessWidget {
  const CalendarAccentPicker({
    super.key,
    required this.currentColor,
    required this.onColorChanged,
  });

  final Color currentColor;
  final ValueChanged<Color> onColorChanged;

  static const _swatchSize = 32.0;
  static const _swatchSpacing = 6.0;
  static const _swatchRadius = BorderRadius.all(Radius.circular(6));

  @override
  Widget build(BuildContext context) {
    final selectedArgb = currentColor.toARGB32();
    final hasPreset = kCalendarAccentPickerColors.any(
      (color) => color.toARGB32() == selectedArgb,
    );
    final lastPreset = kCalendarAccentPickerColors.last;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: _swatchSpacing,
          runSpacing: _swatchSpacing,
          children: [
            for (final color in kCalendarAccentPickerColors.take(
              kCalendarAccentPickerColors.length - 1,
            ))
              _presetSwatch(color, color.toARGB32() == selectedArgb),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _swatchSpacing,
              children: [
                _presetSwatch(
                  lastPreset,
                  lastPreset.toARGB32() == selectedArgb,
                ),
                AppCustomColorSwatch(
                  initialColor: currentColor,
                  selected: !hasPreset,
                  dimension: _swatchSize,
                  shape: const RoundedRectangleBorder(
                    borderRadius: _swatchRadius,
                  ),
                  onColorChanged: onColorChanged,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _presetSwatch(Color color, bool selected) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: _swatchRadius,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            offset: const Offset(0, 1),
            blurRadius: 4,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: _swatchRadius,
          onTap: () => onColorChanged(color),
          child: SizedBox.square(
            dimension: _swatchSize,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: selected ? 1 : 0,
              child: const Icon(Icons.check, color: Colors.white, size: 18),
            ),
          ),
        ),
      ),
    );
  }
}
