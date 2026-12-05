import 'package:chronoapp/core/preferences/custom_colors.dart';
import 'package:chronoapp/core/widgets/app_apply_button.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/core/widgets/app_toast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    required this.onSelectedColorRemoved,
  });

  final List<Widget> presets;
  final Color initialColor;
  final Color? selectedCustomColor;
  final double dimension;
  final double spacing;
  final OutlinedBorder shape;
  final ValueChanged<Color>? onColorChanged;
  final Future<void> Function() onSelectedColorRemoved;

  @override
  ConsumerState<AppColorPalette> createState() => _AppColorPaletteState();
}

class _AppColorPaletteState extends ConsumerState<AppColorPalette> {
  int? _armedColor;
  bool _removing = false;

  @override
  void didUpdateWidget(covariant AppColorPalette oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_armedColor != widget.selectedCustomColor?.toARGB32()) {
      _armedColor = null;
    }
  }

  Future<void> _addColor() async {
    if (_armedColor != null) setState(() => _armedColor = null);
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

  Future<void> _confirmRemoval(int color) async {
    final confirmed = await AppModalSheet.show<bool>(
      context: context,
      builder: (_) => _RemoveColorSheet(
        color: Color(color),
        isSelected: widget.selectedCustomColor?.toARGB32() == color,
      ),
    );
    if (mounted && confirmed == true) await _removeColor(color);
  }

  void _tapColor(int color, ValueChanged<Color> onChanged) {
    if (_armedColor == color) {
      _removeColor(color);
    } else if (widget.selectedCustomColor?.toARGB32() == color) {
      setState(() => _armedColor = color);
    } else {
      if (_armedColor != null) setState(() => _armedColor = null);
      onChanged(Color(color));
    }
  }

  Future<void> _removeColor(int color) async {
    if (_removing) return;
    setState(() {
      _armedColor = null;
      _removing = true;
    });
    HapticFeedback.mediumImpact();
    try {
      await _removeSavedColor(color);
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  Future<void> _removeSavedColor(int color) async {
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
    if (!mounted || widget.selectedCustomColor?.toARGB32() != color) return;
    try {
      await widget.onSelectedColorRemoved();
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Standardfarbe konnte nicht übernommen werden.',
          kind: AppToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ref.watch(customColorsProvider).value ?? const <int>[];
    final scheme = Theme.of(context).colorScheme;
    final onChanged = _removing ? null : widget.onColorChanged;
    final selected = widget.selectedCustomColor?.toARGB32();
    final customTiles = [
      for (final color in colors)
        _PaletteTile(
          key: ValueKey(color),
          label: _armedColor == color
              ? 'Farbe ${_hex(color)} löschen'
              : 'Eigene Farbe ${_hex(color)}',
          dimension: widget.dimension,
          shape: widget.shape,
          background: Color(color),
          icon: _armedColor == color
              ? Icons.delete_outline_rounded
              : selected == color
              ? Icons.check_rounded
              : null,
          selected: selected == color,
          hint: _armedColor == color
              ? null
              : selected == color
              ? 'Erneut tippen zeigt die Löschoption'
              : 'Zum Löschen gedrückt halten',
          onPressed: onChanged == null
              ? null
              : () => _tapColor(color, onChanged),
          onRemove: onChanged == null ? null : () => _confirmRemoval(color),
        ),
      _PaletteTile(
        label: 'Eigene Farbe hinzufügen',
        dimension: widget.dimension,
        shape: widget.shape,
        background: scheme.surfaceContainerHighest,
        icon: Icons.add,
        onPressed: onChanged == null ? null : _addColor,
      ),
    ];

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: widget.spacing,
      runSpacing: widget.spacing,
      children: [
        ...widget.presets.take(widget.presets.length - 1),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: widget.spacing,
          children: [widget.presets.last, customTiles.first],
        ),
        ...customTiles.skip(1),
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
    this.onRemove,
    this.hint,
    this.selected = false,
  });

  final String label;
  final double dimension;
  final OutlinedBorder shape;
  final Color background;
  final IconData? icon;
  final VoidCallback? onPressed;
  final VoidCallback? onRemove;
  final String? hint;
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
      hint: onRemove == null ? null : hint,
      child: Tooltip(
        message: label,
        triggerMode: onRemove == null ? null : TooltipTriggerMode.manual,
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
              onLongPress: onRemove,
              onSecondaryTap: onRemove,
              child: Icon(icon, color: foreground, size: dimension * 0.55),
            ),
          ),
        ),
      ),
    );
  }
}

class _RemoveColorSheet extends StatelessWidget {
  const _RemoveColorSheet({required this.color, required this.isSelected});

  final Color color;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ColorPreview(color),
              const SizedBox(height: 12),
              Text(
                'Eigene Farbe löschen?',
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              if (isSelected) ...[
                const SizedBox(height: 8),
                const Text(
                  'Für diese Auswahl wird die Standardfarbe verwendet.',
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 16),
              OverflowBar(
                alignment: MainAxisAlignment.center,
                spacing: 8,
                overflowSpacing: 8,
                children: [
                  AppApplyButton.cancel(
                    onPressed: () => Navigator.pop(context),
                  ),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.errorContainer,
                      foregroundColor: scheme.onErrorContainer,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Löschen'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorPreview extends StatelessWidget {
  const _ColorPreview(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const SizedBox.square(dimension: 32),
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
  static const _nativePicker = MethodChannel('chrono/color_picker');
  late HSVColor _color = HSVColor.fromColor(widget.initialColor.withAlpha(255));
  bool _useNativePicker =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool _openingPicker = false;

  @override
  void initState() {
    super.initState();
    if (_useNativePicker) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickNativeColor();
      });
    }
  }

  Future<void> _pickNativeColor() async {
    if (_openingPicker) return;
    setState(() => _openingPicker = true);
    final theme = Theme.of(context);
    try {
      final argb = await _nativePicker.invokeMethod<int>('pick', {
        'color': _color.toColor().toARGB32(),
        'tint': theme.colorScheme.primary.toARGB32(),
        'isDark': theme.brightness == Brightness.dark,
      });
      if (mounted && argb != null) {
        _updateColor(HSVColor.fromColor(Color(argb)));
      }
    } on PlatformException {
      _useNativePicker = false;
    } on MissingPluginException {
      _useNativePicker = false;
    } finally {
      if (mounted) setState(() => _openingPicker = false);
    }
  }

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
                  if (_useNativePicker)
                    OutlinedButton.icon(
                      onPressed: _openingPicker ? null : _pickNativeColor,
                      icon: _ColorPreview(color),
                      label: const Text('Farbe auswählen'),
                    )
                  else ...[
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
                        _ColorPreview(color),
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
                  ],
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
                        onPressed: _openingPicker
                            ? null
                            : () => Navigator.pop(context, color),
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
