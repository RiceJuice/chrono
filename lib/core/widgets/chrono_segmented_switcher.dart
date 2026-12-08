import 'dart:math' as math;

import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Höchstzahl an Segmenten, die als segmentiertes Bedienelement erscheinen;
/// darüber gibt es eine scrollbare Chip-Reihe.
const int kChronoSegmentedSwitcherMaxSegments = 4;

const double _kCupertinoSegmentPadding = 14;
const double _kMaterialSegmentPadding = 20;
const double _kCupertinoHeight = 32;
const double _kNativeHeight = 32;
const double _kMaterialHeight = 40;
const double _kMaterialThumbInset = 4;
const double _kChipMinHeight = 44;
const double _kChipGap = AppSpacing.s;
const Duration _kThumbDuration = Duration(milliseconds: 260);

/// Kompakter, zentrierter Umschalter zwischen wenigen Seiten oder Varianten
/// (zum Beispiel Speise-Alternativen oder Reisetage).
///
/// - iOS/macOS ab Version 26: natives Liquid-Glass-Segmentelement
///   ([CNSegmentedControl]).
/// - iOS/macOS darunter (und Web/Tests): [CupertinoSlidingSegmentedControl].
/// - Android und andere: Material-3-Pille mit gleitender Auswahl.
/// - Bei mehr als [kChronoSegmentedSwitcherMaxSegments] Segmenten oder wenn
///   die Beschriftungen (zum Beispiel bei großer Systemschrift) nicht
///   nebeneinander passen, erscheint eine horizontal scrollbare Reihe aus
///   plattformtypischen Chips, die das gewählte Element in den sichtbaren
///   Bereich scrollt.
///
/// Der Umschalter hat keinen eigenen Zustand für die Auswahl: [selectedIndex]
/// kommt von außen, [onChanged] meldet Antippen.
class ChronoSegmentedSwitcher extends StatelessWidget {
  const ChronoSegmentedSwitcher({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.semanticLabels,
    this.padding = EdgeInsets.zero,
    this.haptics = true,
    this.alignment = AlignmentDirectional.centerStart,
  }) : assert(labels.length > 0),
       assert(semanticLabels == null || semanticLabels.length == labels.length);

  /// Ausrichtung des kompakten Umschalters; Standard: bündig an der
  /// Textkante (links).
  final AlignmentGeometry alignment;

  /// Kurze Beschriftungen, eine je Segment.
  final List<String> labels;

  /// Ausführliche Beschriftungen für VoiceOver/TalkBack; Standard: [labels].
  final List<String>? semanticLabels;

  final int selectedIndex;
  final ValueChanged<int> onChanged;

  /// Außenabstand des Bedienelements.
  final EdgeInsetsGeometry padding;

  /// Auswahl-Haptik beim Antippen.
  final bool haptics;

  String _semantic(int index) => semanticLabels?[index] ?? labels[index];

  int get _selected => selectedIndex.clamp(0, labels.length - 1);

  void _select(int index) {
    if (index == selectedIndex) return;
    if (haptics) AppHaptics.selection();
    onChanged(index);
  }

  static bool _isCupertino(TargetPlatform platform) =>
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

  /// Natives Liquid Glass nur auf echtem iOS/macOS ab Version 26.
  static bool get _useNativeGlass =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) &&
      PlatformVersion.shouldUseNativeGlass;

  static TextStyle _labelStyle(
    BuildContext context, {
    required bool cupertino,
  }) {
    final base = Theme.of(context).textTheme;
    return cupertino
        ? const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)
        : (base.labelLarge ?? const TextStyle(fontSize: 14));
  }

  /// Breite der breitesten Beschriftung bei aktueller Textskalierung.
  double _widestLabel(BuildContext context, TextStyle style) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        // Gemessen in der fetteren Schrift des ausgewählten Segments, damit
        // keine Beschriftung abgeschnitten wird.
        text: TextSpan(
          text: label,
          style: style.copyWith(fontWeight: FontWeight.w600),
        ),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }

  @override
  Widget build(BuildContext context) {
    final cupertino = _isCupertino(Theme.of(context).platform);
    final style = _labelStyle(context, cupertino: cupertino);
    final segmentPadding = cupertino
        ? _kCupertinoSegmentPadding
        : _kMaterialSegmentPadding;

    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth =
              _widestLabel(context, style).ceilToDouble() +
              segmentPadding * 2 +
              4;
          final fits =
              constraints.maxWidth.isFinite &&
              labels.length <= kChronoSegmentedSwitcherMaxSegments &&
              segmentWidth * labels.length <= constraints.maxWidth;
          if (!fits) {
            return _ChipRow(
              labels: labels,
              semanticLabels: [
                for (var i = 0; i < labels.length; i++) _semantic(i),
              ],
              selectedIndex: selectedIndex,
              onSelected: _select,
              cupertino: cupertino,
              style: style,
            );
          }
          final Widget control = cupertino
              ? (_useNativeGlass
                    ? _buildNative(context)
                    : SizedBox(
                        // Das Gleit-Segmentelement dehnt sich sonst auf die
                        // volle Breite; 4 = sein innerer Rand.
                        width: segmentWidth * labels.length + 4,
                        child: _buildCupertino(context, style),
                      ))
              : _MaterialPill(
                  labels: labels,
                  semanticLabels: [
                    for (var i = 0; i < labels.length; i++) _semantic(i),
                  ],
                  selectedIndex: _selected,
                  segmentWidth: segmentWidth,
                  style: style,
                  onSelected: _select,
                );
          return Align(alignment: alignment, child: control);
        },
      ),
    );
  }

  Widget _buildNative(BuildContext context) {
    return Semantics(
      container: true,
      label: _semantic(_selected),
      child: CNSegmentedControl(
        labels: labels,
        selectedIndex: _selected,
        height: _kNativeHeight,
        shrinkWrap: true,
        onValueChanged: _select,
      ),
    );
  }

  Widget _buildCupertino(BuildContext context, TextStyle style) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final track = scheme.surfaceContainerHighest;
    return CupertinoSlidingSegmentedControl<int>(
      groupValue: _selected,
      backgroundColor: track,
      thumbColor: dark
          ? Color.alphaBlend(scheme.onSurface.withValues(alpha: 0.18), track)
          : scheme.surface,
      onValueChanged: (value) {
        if (value != null) _select(value);
      },
      children: {
        for (var i = 0; i < labels.length; i++)
          i: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _kCupertinoHeight - 4),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _kCupertinoSegmentPadding,
              ),
              child: Center(
                widthFactor: 1,
                child: Semantics(
                  label: _semantic(i),
                  selected: i == _selected,
                  button: true,
                  excludeSemantics: true,
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    style: style.copyWith(color: scheme.onSurface),
                  ),
                ),
              ),
            ),
          ),
      },
    );
  }
}

/// Material-3-Pille: Stadion-Spur mit gleitender Auswahlfläche.
class _MaterialPill extends StatelessWidget {
  const _MaterialPill({
    required this.labels,
    required this.semanticLabels,
    required this.selectedIndex,
    required this.segmentWidth,
    required this.style,
    required this.onSelected,
  });

  final List<String> labels;
  final List<String> semanticLabels;
  final int selectedIndex;
  final double segmentWidth;
  final TextStyle style;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Markenfarbe als Auswahl: im hellen Modus Dunkelblau, im dunklen Sand
    // (secondaryContainer ist im Chrono-Schema nicht definiert).
    final dark = scheme.brightness == Brightness.dark;
    final thumbColor = dark ? scheme.primary : scheme.secondary;
    // Surface ist im hellen Modus weiß auf Dunkelblau, im dunklen fast schwarz
    // auf Sand: in beiden Fällen ausreichend Kontrast.
    final onThumb = scheme.surface;
    final count = labels.length;
    final width = segmentWidth * count;
    final thumbAlign = count == 1 ? 0.0 : -1 + 2 * selectedIndex / (count - 1);

    // Die Spur ist 40 hoch; vertikales Polster macht die Trefferfläche 48 hoch
    // (Taps im Polster werden dem Segment unter dem Finger zugeordnet).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final x = details.localPosition.dx;
        onSelected((x / segmentWidth).floor().clamp(0, count - 1));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SizedBox(
          width: width,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _kMaterialHeight),
            child: Material(
              color: scheme.surfaceContainerHighest,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(_kMaterialThumbInset),
                      child: AnimatedAlign(
                        alignment: Alignment(thumbAlign, 0),
                        duration: _kThumbDuration,
                        curve: Curves.easeOutCubic,
                        child: FractionallySizedBox(
                          widthFactor: 1 / count,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: thumbColor,
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(child: _segment(context, scheme, onThumb, i)),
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

  Widget _segment(
    BuildContext context,
    ColorScheme scheme,
    Color onThumb,
    int index,
  ) {
    final selected = index == selectedIndex;
    return Semantics(
      label: semanticLabels[index],
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      excludeSemantics: true,
      onTap: () => onSelected(index),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onSelected(index),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _kMaterialHeight),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: _kThumbDuration,
              style: style.copyWith(
                color: selected ? onThumb : scheme.onSurfaceVariant,
              ),
              child: Text(
                labels[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Scrollbare Chip-Reihe (viele Segmente oder wenig Platz).
class _ChipRow extends StatefulWidget {
  const _ChipRow({
    required this.labels,
    required this.semanticLabels,
    required this.selectedIndex,
    required this.onSelected,
    required this.cupertino,
    required this.style,
  });

  final List<String> labels;
  final List<String> semanticLabels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool cupertino;
  final TextStyle style;

  @override
  State<_ChipRow> createState() => _ChipRowState();
}

class _ChipRowState extends State<_ChipRow> {
  late List<GlobalKey> _keys;

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.labels.length, (_) => GlobalKey());
    _scrollToSelected(animate: false);
  }

  @override
  void didUpdateWidget(covariant _ChipRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.labels.length != widget.labels.length) {
      _keys = List.generate(widget.labels.length, (_) => GlobalKey());
    }
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _scrollToSelected(animate: true);
    }
  }

  void _scrollToSelected({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final index = widget.selectedIndex;
      if (index < 0 || index >= _keys.length) return;
      final context = _keys[index].currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: animate ? const Duration(milliseconds: 240) : Duration.zero,
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      child: Row(
        children: [
          for (var i = 0; i < widget.labels.length; i++) ...[
            if (i > 0) const SizedBox(width: _kChipGap),
            KeyedSubtree(key: _keys[i], child: _buildChip(context, i)),
          ],
        ],
      ),
    );
  }

  Widget _buildChip(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final selected = index == widget.selectedIndex;
    final dark = scheme.brightness == Brightness.dark;
    final fill = dark ? scheme.primary : scheme.secondary;
    final onFill = scheme.surface;

    if (!widget.cupertino) {
      return Semantics(
        label: widget.semanticLabels[index],
        selected: selected,
        button: true,
        excludeSemantics: true,
        onTap: () => widget.onSelected(index),
        child: ChoiceChip(
          label: Text(widget.labels[index]),
          selected: selected,
          showCheckmark: false,
          selectedColor: fill,
          labelStyle: widget.style.copyWith(
            color: selected ? onFill : scheme.onSurface,
          ),
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: (_) => widget.onSelected(index),
        ),
      );
    }

    return Semantics(
      label: widget.semanticLabels[index],
      selected: selected,
      button: true,
      excludeSemantics: true,
      onTap: () => widget.onSelected(index),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelected(index),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _kChipMinHeight),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.l,
                vertical: AppSpacing.s,
              ),
              decoration: BoxDecoration(
                color: selected ? fill : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                widget.labels[index],
                style: widget.style.copyWith(
                  color: selected ? onFill : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
