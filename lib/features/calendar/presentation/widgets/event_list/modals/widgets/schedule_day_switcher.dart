import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';

/// Abstand der gleitenden Auswahl zum Rand der Spur.
const double _kThumbInset = 2;

/// Mindesthöhe (Trefferfläche) des Umschalters.
const double _kHeight = 36;

const Duration _kSlideDuration = Duration(milliseconds: 260);

/// Tages-Umschalter im Ablaufplan mehrtägiger Termine.
///
/// Auf allen Plattformen in der Optik des iOS-Segmentelements: volle Breite,
/// gleich breite Segmente, gleitende helle Auswahl mit leichtem Schatten.
/// Die Ecken entsprechen den Ablaufplan-Karten ([AppRadius.s], Squircle).
class ScheduleDaySwitcher extends StatelessWidget {
  const ScheduleDaySwitcher({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.semanticLabels,
  }) : assert(labels.length > 0),
       assert(semanticLabels == null || semanticLabels.length == labels.length);

  /// Kurze Beschriftungen, z. B. „Fr 11.12.“.
  final List<String> labels;

  /// Ausführliche Beschriftungen für VoiceOver/TalkBack; Standard: [labels].
  final List<String>? semanticLabels;

  final int selectedIndex;
  final ValueChanged<int> onChanged;

  int get _selected => selectedIndex.clamp(0, labels.length - 1);

  void _select(int index) {
    if (index == _selected) return;
    AppHaptics.selection();
    onChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final track = scheme.surfaceContainerHighest;
    final thumb = dark
        ? Color.alphaBlend(scheme.onSurface.withValues(alpha: 0.18), track)
        : scheme.surface;
    final baseStyle =
        Theme.of(context).textTheme.labelLarge ?? const TextStyle(fontSize: 14);
    final count = labels.length;

    return ClipSmoothRect(
      radius: AppSquircle.borderRadius(AppRadius.s),
      child: ColoredBox(
        color: track,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _kHeight),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final segmentWidth =
                  (constraints.maxWidth - 2 * _kThumbInset) / count;
              return Stack(
                children: [
                  // Gleitende Auswahl.
                  AnimatedPositioned(
                    duration: _kSlideDuration,
                    curve: Curves.easeOutCubic,
                    top: _kThumbInset,
                    bottom: _kThumbInset,
                    left: _kThumbInset + segmentWidth * _selected,
                    width: segmentWidth,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: thumb,
                        shape: SmoothRectangleBorder(
                          borderRadius: AppSquircle.borderRadiusNested(
                            outerRadius: AppRadius.s,
                            inset: _kThumbInset,
                          ),
                        ),
                        shadows: dark
                            ? null
                            : [
                                BoxShadow(
                                  color: scheme.shadow.withValues(alpha: 0.12),
                                  offset: const Offset(0, 3),
                                  blurRadius: 8,
                                ),
                                BoxShadow(
                                  color: scheme.shadow.withValues(alpha: 0.04),
                                  offset: const Offset(0, 3),
                                  blurRadius: 1,
                                ),
                              ],
                      ),
                    ),
                  ),
                  // Trennlinien zwischen zwei nicht ausgewählten Segmenten.
                  for (var i = 1; i < count; i++)
                    Positioned(
                      left: _kThumbInset + segmentWidth * i - 0.5,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _Separator(
                          visible: i != _selected && i - 1 != _selected,
                          color: scheme.onSurface.withValues(alpha: 0.14),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(_kThumbInset),
                    child: Row(
                      children: [
                        for (var i = 0; i < count; i++)
                          Expanded(
                            child: _Segment(
                              label: labels[i],
                              semanticLabel: semanticLabels?[i] ?? labels[i],
                              selected: i == _selected,
                              style: baseStyle.copyWith(
                                color: scheme.onSurface,
                              ),
                              onTap: () => _select(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final bool selected;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xs,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedDefaultTextStyle(
                duration: _kSlideDuration,
                style: style.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
                child: Text(label, maxLines: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Feine Trennlinie zwischen zwei nicht ausgewählten Segmenten.
class _Separator extends StatelessWidget {
  const _Separator({required this.visible, required this.color});

  final bool visible;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: _kSlideDuration,
      opacity: visible ? 1 : 0,
      child: SizedBox(width: 1, height: 16, child: ColoredBox(color: color)),
    );
  }
}
