import 'package:chronoapp/features/settings/presentation/widgets/tuning_glass_surface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;

/// Die Frequenz lässt sich direkt an der Hertz-Anzeige verschieben.
class TuningFrequencyControl extends StatefulWidget {
  const TuningFrequencyControl({
    super.key,
    required this.frequency,
    required this.onChanged,
  });

  final double frequency;
  final ValueChanged<double> onChanged;

  @override
  State<TuningFrequencyControl> createState() => _TuningFrequencyControlState();
}

class _TuningFrequencyControlState extends State<TuningFrequencyControl> {
  static const _min = 60.0;
  static const _max = 2100.0;
  static const _pixelsPerStep = 8.0;
  static final _format = NumberFormat('0.##', 'de');

  double? _dragFrequency;
  double _remainingPixels = 0;
  bool _focused = false;

  String _display(double frequency) => '${_format.format(frequency)} Hz';

  double _stepped(double frequency, int steps) {
    final start = steps > 0
        ? frequency.floorToDouble()
        : frequency.ceilToDouble();
    return (start + steps).clamp(_min, _max);
  }

  void _adjust(int steps) {
    final next = _stepped(widget.frequency, steps);
    if (next != widget.frequency) widget.onChanged(next);
  }

  void _startDrag(DragStartDetails details) {
    _remainingPixels = 0;
    setState(() => _dragFrequency = widget.frequency);
  }

  void _updateDrag(DragUpdateDetails details) {
    _remainingPixels += details.delta.dx;
    final steps = _remainingPixels ~/ _pixelsPerStep;
    if (steps == 0) return;
    _remainingPixels -= steps * _pixelsPerStep;

    final previous = _dragFrequency!;
    final next = _stepped(previous, steps);
    if (next == previous) return;
    _dragFrequency = next;
    widget.onChanged(next);
  }

  void _finishDrag() {
    if (_dragFrequency == null) return;
    setState(() => _dragFrequency = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dragging = _dragFrequency != null;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 170);
    final value = widget.frequency;
    return Semantics(
      excludeSemantics: true,
      label: 'Frequenz',
      value: _display(value),
      increasedValue: value < _max ? _display(_stepped(value, 1)) : null,
      decreasedValue: value > _min ? _display(_stepped(value, -1)) : null,
      onIncrease: value < _max ? () => _adjust(1) : null,
      onDecrease: value > _min ? () => _adjust(-1) : null,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _adjust(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _adjust(1),
        },
        child: Focus(
          includeSemantics: false,
          onFocusChange: (focused) => setState(() => _focused = focused),
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            gestures: {
              HorizontalDragGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    HorizontalDragGestureRecognizer
                  >(
                    HorizontalDragGestureRecognizer.new,
                    (recognizer) => recognizer
                      ..onlyAcceptDragOnThreshold = true
                      ..onStart = _startDrag
                      ..onUpdate = _updateDrag
                      ..onCancel = _finishDrag
                      ..onEnd = (_) => _finishDrag(),
                  ),
            },
            child: SizedBox(
              width: 248,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: AnimatedScale(
                        scale: dragging ? 1 : 0.86,
                        curve: Curves.easeOutCubic,
                        duration: duration,
                        child: AnimatedOpacity(
                          opacity: dragging ? 1 : 0,
                          duration: duration,
                          child: TuningGlassSurface(
                            fallback: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  scheme.surfaceContainerHighest.withValues(
                                    alpha: 0.72,
                                  ),
                                  scheme.primaryContainer.withValues(
                                    alpha: 0.26,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: dragging ? 0.0 : 0.62),
                        duration: duration,
                        builder: (context, opacity, label) {
                          final hintColor = scheme.onSurfaceVariant.withValues(
                            alpha: opacity,
                          );
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            textDirection: TextDirection.ltr,
                            children: [
                              Icon(
                                Icons.chevron_left_rounded,
                                size: 18,
                                color: hintColor,
                              ),
                              const SizedBox(width: 6),
                              Flexible(child: label!),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: hintColor,
                              ),
                            ],
                          );
                        },
                        child: Text(
                          _display(value),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: scheme.primary,
                            decoration: _focused
                                ? TextDecoration.underline
                                : null,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
