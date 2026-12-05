import 'package:chronoapp/core/widgets/app_color_palette.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/accent_picker_colors.dart';
import 'package:flutter/material.dart';

class CalendarAccentPicker extends StatelessWidget {
  const CalendarAccentPicker({
    super.key,
    required this.currentColor,
    required this.onColorChanged,
    required this.canReset,
    required this.onResetColor,
  });

  final Color currentColor;
  final ValueChanged<Color> onColorChanged;
  final bool canReset;
  final Future<void> Function() onResetColor;

  static const _swatchSize = 32.0;
  static const _swatchSpacing = 6.0;
  static const _swatchRadius = BorderRadius.all(Radius.circular(6));

  @override
  Widget build(BuildContext context) {
    final selectedArgb = currentColor.toARGB32();
    final hasPreset = kCalendarAccentPickerColors.any(
      (color) => color.toARGB32() == selectedArgb,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: AppColorPalette(
        presets: [
          for (final color in kCalendarAccentPickerColors)
            _presetSwatch(color, color.toARGB32() == selectedArgb),
        ],
        initialColor: currentColor,
        selectedCustomColor: hasPreset ? null : currentColor,
        dimension: _swatchSize,
        spacing: _swatchSpacing,
        shape: const RoundedRectangleBorder(borderRadius: _swatchRadius),
        onColorChanged: onColorChanged,
        canReset: canReset,
        onResetColor: onResetColor,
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
