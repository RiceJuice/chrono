import 'package:chronoapp/core/widgets/app_apply_button.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

/// A palette's final swatch, styled to match the surrounding presets.
class AppCustomColorSwatch extends StatelessWidget {
  const AppCustomColorSwatch({
    super.key,
    required this.initialColor,
    required this.selected,
    required this.dimension,
    required this.shape,
    required this.onColorChanged,
  });

  final Color initialColor;
  final bool selected;
  final double dimension;
  final OutlinedBorder shape;
  final ValueChanged<Color>? onColorChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected
        ? (ThemeData.estimateBrightnessForColor(initialColor) == Brightness.dark
              ? Colors.white
              : Colors.black87)
        : scheme.onSurfaceVariant;
    final onChanged = onColorChanged;

    return Semantics(
      button: true,
      selected: selected,
      enabled: onChanged != null,
      child: Tooltip(
        message: 'Eigene Farbe',
        child: SizedBox.square(
          dimension: dimension,
          child: Material(
            color: selected ? initialColor : scheme.surfaceContainerHighest,
            shape: shape.copyWith(
              side: BorderSide(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: shape,
              onTap: onChanged == null
                  ? null
                  : () async {
                      final color = await AppModalSheet.show<Color>(
                        context: context,
                        builder: (_) => _CustomColorSheet(initialColor),
                      );
                      if (context.mounted && color != null) onChanged(color);
                    },
              child: Icon(
                selected ? Icons.check_rounded : Icons.add,
                color: foreground,
                size: dimension * 0.55,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomColorSheet extends StatefulWidget {
  const _CustomColorSheet(this.initialColor);

  final Color initialColor;

  @override
  State<_CustomColorSheet> createState() => _CustomColorSheetState();
}

class _CustomColorSheetState extends State<_CustomColorSheet> {
  late HSVColor _color = HSVColor.fromColor(widget.initialColor.withAlpha(255));

  void _updateColor(HSVColor color) => setState(() => _color = color);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _color.toColor();

    return AppModalSheetChrome(
      constraints: BoxConstraints(
        maxHeight: appSheetHeightBelowSystemUi(context),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            24,
            20 + appSheetViewMediaQuery(context).viewPadding.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Eigene Farbe', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 16),
                  // The wheel's selection handle extends beyond its edge.
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 200),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Semantics(
                          label: 'Farbkreis für Farbton und Sättigung',
                          child: ColorPickerArea(
                            _color.withValue(1),
                            (color) =>
                                _updateColor(color.withValue(_color.value)),
                            PaletteType.hueWheel,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          border: Border.all(color: theme.colorScheme.outline),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const SizedBox.square(dimension: 32),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Helligkeit',
                              style: theme.textTheme.labelLarge,
                            ),
                            Semantics(
                              label: 'Helligkeit',
                              child: Slider(
                                value: _color.value,
                                onChanged: (value) =>
                                    _updateColor(_color.withValue(value)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    overflowSpacing: 8,
                    children: [
                      AppApplyButton.cancel(
                        onPressed: () => Navigator.pop(context),
                      ),
                      AppApplyButton(
                        onPressed: () => Navigator.pop(context, color),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
