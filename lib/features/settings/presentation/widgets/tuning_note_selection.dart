import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_note.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_glass_surface.dart';
import 'package:flutter/material.dart';

/// Die Glasmarkierung folgt dem Finger über die Stammtöne.
class TuningNotePicker extends StatefulWidget {
  const TuningNotePicker({super.key, required this.onSelected, this.onHover});

  final ValueChanged<TuningNote> onSelected;

  /// Die Markierung gleitet beim Ziehen über einen anderen Stammton.
  final ValueChanged<TuningNote>? onHover;

  @override
  State<TuningNotePicker> createState() => _TuningNotePickerState();
}

class _TuningNotePickerState extends State<TuningNotePicker> {
  double? _position;

  void _move(double x, double width) {
    final position = (x / width - 0.5).clamp(
      0.0,
      (TuningNote.values.length - 1).toDouble(),
    );
    final previous = _position?.round();
    setState(() => _position = position);
    if (position.round() != previous) {
      widget.onHover?.call(TuningNote.values[position.round()]);
    }
  }

  void _finishDrag() {
    final position = _position;
    if (position == null) return;
    setState(() => _position = null);
    widget.onSelected(TuningNote.values[position.round()]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 64,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cellWidth = constraints.maxWidth / TuningNote.values.length;
          final diameter = math.min(cellWidth, 48.0);
          final position = _position;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) =>
                _move(details.localPosition.dx, cellWidth),
            onHorizontalDragUpdate: (details) =>
                _move(details.localPosition.dx, cellWidth),
            onHorizontalDragEnd: (_) => _finishDrag(),
            onHorizontalDragCancel: () => setState(() => _position = null),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Eine Glasleiste zeigt, dass die Stammtöne antippbar sind.
                const Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: _NoteBarGlass(),
                  ),
                ),
                if (position != null)
                  Positioned(
                    left: (position + 0.5) * cellWidth - diameter / 2,
                    width: diameter,
                    height: diameter,
                    child: const _SelectionGlass(circular: true),
                  ),
                Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    for (final note in TuningNote.values)
                      Expanded(
                        child: SizedBox(
                          height: 64,
                          child: _PitchTile(
                            label: note.label,
                            selected: position?.round() == note.index,
                            style: theme.textTheme.titleMedium,
                            onTap: () => widget.onSelected(note),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Alle Vorzeichen und Oktaven des gewählten Stammtons in Tonhöhenreihenfolge.
class TuningPitchCarousel extends StatefulWidget {
  const TuningPitchCarousel({
    super.key,
    required this.pitch,
    required this.onSelected,
  });

  final TuningPitchName pitch;
  final ValueChanged<TuningPitchName> onSelected;

  @override
  State<TuningPitchCarousel> createState() => _TuningPitchCarouselState();
}

class _TuningPitchCarouselState extends State<TuningPitchCarousel> {
  static const _viewportFraction = 0.34;
  late final _pitches = [
    for (
      var octave = tuningForkMinOctave;
      octave <= tuningForkMaxOctave;
      octave++
    )
      for (final accidental in TuningAccidental.values)
        TuningPitchName(widget.pitch.note, accidental, octave),
  ];
  late int _selected = _pitches.indexOf(widget.pitch);
  late final _controller = PageController(
    initialPage: _selected,
    keepPage: false,
    viewportFraction: _viewportFraction,
  );

  void _select(int index) {
    if (index == _selected) return;
    setState(() => _selected = index);
    widget.onSelected(_pitches[index]);
  }

  @override
  void didUpdateWidget(TuningPitchCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = _pitches.indexOf(widget.pitch);
    if (index == _selected) return;
    _selected = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selected == index && _controller.hasClients) {
        _controller.jumpToPage(index);
      }
    });
  }

  void _goTo(int index) {
    if (index == _selected) {
      widget.onSelected(_pitches[index]);
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(index);
    } else {
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 64,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const FractionallySizedBox(
            widthFactor: _viewportFraction,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: SizedBox(height: 48, child: _SelectionGlass()),
            ),
          ),
          PageView.builder(
            controller: _controller,
            itemCount: _pitches.length,
            onPageChanged: _select,
            allowImplicitScrolling: true,
            itemBuilder: (context, index) {
              final pitch = _pitches[index];
              final mark = switch (pitch.accidental) {
                TuningAccidental.flat => '♭',
                TuningAccidental.natural => '',
                TuningAccidental.sharp => '♯',
              };
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                child: _PitchTile(
                  label: '${pitch.note.label}$mark${pitch.octave}',
                  spokenLabel: [
                    pitch.note.label,
                    if (mark.isNotEmpty) pitch.accidental.label,
                    'Oktave ${pitch.octave}',
                  ].join(', '),
                  selected: index == _selected,
                  style: index == _selected
                      ? theme.textTheme.headlineSmall
                      : theme.textTheme.titleMedium,
                  onTap: () => _goTo(index),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PitchTile extends StatelessWidget {
  const _PitchTile({
    required this.label,
    this.spokenLabel,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final String label;
  final String? spokenLabel;
  final bool selected;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: spokenLabel ?? label,
      selected: selected,
      button: true,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: style?.copyWith(
                      color: selected
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteBarGlass extends StatelessWidget {
  const _NoteBarGlass();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TuningGlassSurface(
      fallback: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
    );
  }
}

class _SelectionGlass extends StatelessWidget {
  const _SelectionGlass({this.circular = false});

  final bool circular;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TuningGlassSurface(
      circular: circular,
      fallback: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            scheme.surfaceContainerHighest.withValues(alpha: 0.85),
            scheme.primaryContainer.withValues(alpha: 0.52),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.09),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
    );
  }
}
