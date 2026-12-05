import 'package:chronoapp/core/preferences/custom_colors.dart';
import 'package:chronoapp/core/widgets/app_apply_button.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/core/widgets/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppColorPalette extends ConsumerStatefulWidget {
  const AppColorPalette({
    super.key,
    required this.presets,
    required this.initialColor,
    required this.selectedCustomColor,
    required this.dimension,
    required this.spacing,
    required this.shape,
    required this.onColorChanged,
  });

  final List<Widget> presets;
  final Color initialColor;
  final Color? selectedCustomColor;
  final double dimension;
  final double spacing;
  final OutlinedBorder shape;
  final ValueChanged<Color>? onColorChanged;

  @override
  ConsumerState<AppColorPalette> createState() => _AppColorPaletteState();
}

class _AppColorPaletteState extends ConsumerState<AppColorPalette> {
  bool _editing = false;

  Future<void> _addColor() async {
    final onChanged = widget.onColorChanged;
    final color = await AppModalSheet.show<Color>(
      context: context,
      builder: (_) => _CustomColorSheet(widget.initialColor),
    );
    if (!mounted || color == null) return;

    onChanged?.call(color);
    try {
      await ref.read(customColorsProvider.notifier).add(color);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Farbe konnte nicht gespeichert werden.',
          kind: AppToastKind.error,
        );
      }
    }
  }

  Future<void> _removeColor(int color) async {
    try {
      await ref.read(customColorsProvider.notifier).remove(color);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Farbe konnte nicht gelöscht werden.',
          kind: AppToastKind.error,
        );
      }
      return;
    }
    if (mounted && ref.read(customColorsProvider).value?.isEmpty == true) {
      setState(() => _editing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ref.watch(customColorsProvider).value ?? const <int>[];
    final scheme = Theme.of(context).colorScheme;
    final canChange = widget.onColorChanged != null;
    final selected = widget.selectedCustomColor?.toARGB32();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: widget.spacing,
          runSpacing: widget.spacing,
          children: [
            ...widget.presets.take(widget.presets.length - 1),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: widget.spacing,
              children: [
                widget.presets.last,
                _PaletteTile(
                  label: 'Eigene Farbe hinzufügen',
                  dimension: widget.dimension,
                  shape: widget.shape,
                  background: scheme.surfaceContainerHighest,
                  icon: Icons.add,
                  onPressed: canChange ? _addColor : null,
                ),
              ],
            ),
          ],
        ),
        if (colors.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                'Eigene Farben',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              TextButton(
                onPressed: canChange
                    ? () => setState(() => _editing = !_editing)
                    : null,
                child: Text(_editing ? 'Fertig' : 'Bearbeiten'),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: widget.spacing,
            runSpacing: widget.spacing,
            children: [
              for (final color in colors)
                _PaletteTile(
                  key: ValueKey(color),
                  label: _editing
                      ? 'Farbe ${_hex(color)} löschen'
                      : 'Eigene Farbe ${_hex(color)}',
                  dimension: widget.dimension,
                  shape: widget.shape,
                  background: Color(color),
                  icon: _editing
                      ? Icons.close_rounded
                      : selected == color
                      ? Icons.check_rounded
                      : null,
                  selected: !_editing && selected == color,
                  onPressed: !canChange
                      ? null
                      : _editing
                      ? () => _removeColor(color)
                      : () => widget.onColorChanged?.call(Color(color)),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _hex(int color) =>
      '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

class _PaletteTile extends StatelessWidget {
  const _PaletteTile({
    super.key,
    required this.label,
    required this.dimension,
    required this.shape,
    required this.background,
    required this.icon,
    required this.onPressed,
    this.selected = false,
  });

  final String label;
  final double dimension;
  final OutlinedBorder shape;
  final Color background;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : Colors.black87;

    return Semantics(
      button: true,
      selected: selected,
      enabled: onPressed != null,
      child: Tooltip(
        message: label,
        child: SizedBox.square(
          dimension: dimension,
          child: Material(
            color: background,
            shape: shape.copyWith(
              side: BorderSide(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: shape,
              onTap: onPressed,
              child: Icon(icon, color: foreground, size: dimension * 0.55),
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
                  Text(
                    'Eigene Farbe hinzufügen',
                    style: theme.textTheme.titleLarge,
                  ),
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
                        label: 'Hinzufügen',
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
