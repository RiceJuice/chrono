import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_note.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_glass_surface.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart'
    show PlatformVersion;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Die Glasmarkierung folgt dem Finger über die Stammtöne.
///
/// Ab iOS 26 ist die Leiste eine echte UIKit-Tab-Bar
/// (`ios/Runner/TuningNoteTabBar.swift`) mit derselben Liquid-Glass-Linse wie
/// die untere Navigationsleiste. Sonst zeichnet Flutter die Markierung.
class TuningNotePicker extends StatefulWidget {
  const TuningNotePicker({
    super.key,
    required this.onSelected,
    this.onHover,
    this.selected,
  });

  final ValueChanged<TuningNote> onSelected;

  /// Zuletzt gewählter Stammton; die native Tab-Bar zeigt ihn als Auswahl.
  final TuningNote? selected;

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
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return _buildFlutterBar(context);
    }
    if (PlatformVersion.isIOS26OrLater) return _buildNativeBar();
    return FutureBuilder<bool>(
      future: tuningIosSupportsNativeGlass,
      builder: (context, support) =>
          support.data == true ? _buildNativeBar() : _buildFlutterBar(context),
    );
  }

  Widget _buildNativeBar() => _NativeNoteTabBar(
    selected: widget.selected,
    onSelected: widget.onSelected,
    onHover: widget.onHover,
  );

  Widget _buildFlutterBar(BuildContext context) {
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

/// Native Tab-Bar für die Stammtöne (nur iOS 26+).
///
/// Die Höhe ist auf die Tonleiste abgestimmt, damit die Glaslinse beim Wischen
/// genau eine Tonzelle umfasst und nicht die Maße der unteren Tab-Bar erbt.
class _NativeNoteTabBar extends StatefulWidget {
  const _NativeNoteTabBar({
    required this.selected,
    required this.onSelected,
    this.onHover,
  });

  final TuningNote? selected;
  final ValueChanged<TuningNote> onSelected;
  final ValueChanged<TuningNote>? onHover;

  @override
  State<_NativeNoteTabBar> createState() => _NativeNoteTabBarState();
}

class _NativeNoteTabBarState extends State<_NativeNoteTabBar> {
  static const _viewType = 'chrono/tuning_note_bar';

  /// Höhe der Glasleiste; sie füllt die 64 Punkte hohe Tonzeile, damit die
  /// Leiste bei sieben Tönen nicht gestreckt wirkt.
  static const _barHeight = 64.0;

  MethodChannel? _channel;
  (int, int, bool)? _lastSent;

  Map<String, Object?> _params(BuildContext context) {
    final theme = Theme.of(context);
    return {
      'labels': [for (final note in TuningNote.values) note.label],
      'spokenLabels': [
        for (final note in TuningNote.values) 'Ton ${note.label}',
      ],
      'selectedIndex': widget.selected?.index ?? -1,
      'tint': theme.colorScheme.primary.toARGB32(),
      'isDark': theme.brightness == Brightness.dark,
    };
  }

  (int, int, bool) _signature(Map<String, Object?> params) => (
    params['selectedIndex']! as int,
    params['tint']! as int,
    params['isDark']! as bool,
  );

  void _created(int id) {
    _channel = MethodChannel('$_viewType/$id')..setMethodCallHandler(_handle);
  }

  Future<void> _handle(MethodCall call) async {
    if (!mounted) return;
    final index = call.arguments;
    if (index is! int || index < 0 || index >= TuningNote.values.length) {
      return;
    }
    final note = TuningNote.values[index];
    switch (call.method) {
      case 'hover':
        widget.onHover?.call(note);
      case 'selected':
        widget.onSelected(note);
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final params = _params(context);
    final signature = _signature(params);
    final channel = _channel;
    if (_lastSent == null) {
      _lastSent = signature;
    } else if (channel != null && signature != _lastSent) {
      _lastSent = signature;
      channel.invokeMethod<void>('update', params);
    }
    return SizedBox(
      height: 64,
      child: Center(
        child: SizedBox(
          height: _barHeight,
          child: UiKitView(
            viewType: _viewType,
            creationParams: params,
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: _created,
            // Die Tab-Bar braucht jeden Wisch selbst, damit die Linse dem
            // Finger folgt.
            gestureRecognizers: {
              Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
            },
          ),
        ),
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
