import 'package:chronoapp/features/settings/domain/tuning_note.dart';
import 'package:chronoapp/features/settings/domain/tuning_pitch_reading.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_monitor.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_accent.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_accidental_mark.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_glass_surface.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart'
    show CNGlassEffectShape, LiquidGlassConfig, LiquidGlassContainer;
import 'package:flutter/material.dart';

/// Bereich der Cent-Anzeige links und rechts der Mitte.
const _meterRangeCents = 50.0;

/// Zeigt, welchen Ton man gerade singt.
class TuningPitchReadout extends StatelessWidget {
  const TuningPitchReadout({
    super.key,
    required this.status,
    required this.reading,
    required this.isDrownedOut,
    required this.target,
  });

  final TuningPitchMonitorStatus status;
  final TuningPitchReading? reading;

  /// Die Stimmgabel klingt gerade lauter als eine Stimme.
  final bool isDrownedOut;

  /// Gewählter Ton der Stimmgabel. Bestimmt die Schreibweise und ob der
  /// gesungene Ton ihn trifft.
  final TuningPitchName target;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reading = this.reading;
    final message = switch (status) {
      TuningPitchMonitorStatus.off ||
      TuningPitchMonitorStatus.starting => 'Mikrofon startet …',
      TuningPitchMonitorStatus.listening when isDrownedOut =>
        'Stimmgabel klingt …',
      TuningPitchMonitorStatus.listening when reading == null =>
        'Sing einen Ton',
      TuningPitchMonitorStatus.listening => null,
    };

    // Eine Mindesthöhe hält die Anzeige beim Wechsel zwischen Hinweis und
    // Messung ruhig; größere Schrift darf sie wachsen lassen.
    final content = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 96,
        minWidth: double.infinity,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: message != null || reading == null
            ? _Message(message ?? '')
            : _Reading(reading: reading, target: target),
      ),
    );

    if (tuningUsesNativeGlass) {
      return LiquidGlassContainer(
        config: const LiquidGlassConfig(
          shape: CNGlassEffectShape.rect,
          cornerRadius: 18,
        ),
        child: content,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: content,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({required this.reading, required this.target});

  final TuningPitchReading reading;
  final TuningPitchName target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onAccent = tuningOnAccent(scheme);
    final name = TuningPitchName.fromMidi(reading.midiNote, preferred: target);
    // Getroffen ist der Zielton auch eine Oktave höher oder tiefer.
    final hitsTarget = reading.midiNote % 12 == target.midi % 12;
    final deviation = _deviationLabel(reading);
    final deviationStyle = theme.textTheme.labelLarge?.copyWith(
      color: reading.isInTune ? onAccent : scheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final noteName = _NoteName(
      name,
      color: hitsTarget ? onAccent : scheme.onSurface,
    );
    final frequency = '${reading.frequency.round()} Hz';

    return Semantics(
      label: 'Du singst $frequency, ${_spokenName(name)}, $deviation',
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bei großer Systemschrift brechen die Zeilen um, statt
            // überzulaufen.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Du singst',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (reading.isInTune)
                  _AccentPill(child: Text(deviation, style: deviationStyle))
                else
                  Text(deviation, style: deviationStyle),
              ],
            ),
            const SizedBox(height: 2),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  frequency,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (hitsTarget) _AccentPill(child: noteName) else noteName,
              ],
            ),
            const SizedBox(height: 8),
            _CentsMeter(cents: reading.cents),
          ],
        ),
      ),
    );
  }

  static String _deviationLabel(TuningPitchReading reading) {
    if (reading.isInTune) return 'Sauber';
    final cents = reading.cents.round();
    return cents < 0 ? '${-cents} Cent zu tief' : '$cents Cent zu hoch';
  }

  static String _spokenName(TuningPitchName name) {
    final accidental = name.accidental == TuningAccidental.natural
        ? ''
        : ' ${name.accidental.label}';
    return '${name.note.label}$accidental, Oktave ${name.octave}';
  }
}

/// Hebt einen Treffer mit der Akzentfarbe hervor.
class _AccentPill extends StatelessWidget {
  const _AccentPill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: child,
      ),
    );
  }
}

class _NoteName extends StatelessWidget {
  const _NoteName(this.name, {required this.color});

  final TuningPitchName name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Wie die Notenkacheln der Stimmgabel, damit Töne überall gleich aussehen.
    final style = Theme.of(context).textTheme.titleMedium?.copyWith(
      fontSize: 22,
      color: color,
      fontWeight: FontWeight.w600,
    );
    return Text.rich(
      TextSpan(
        text: name.note.label,
        children: [
          if (name.accidental != TuningAccidental.natural)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: TuningAccidentalMark(name.accidental, color: color),
            ),
          TextSpan(
            text: ' ${name.octave}',
            style: const TextStyle(fontSize: 15),
          ),
        ],
      ),
      style: style,
    );
  }
}

/// Zeiger von -50 bis +50 Cent; die Mitte markiert den sauberen Bereich.
class _CentsMeter extends StatelessWidget {
  const _CentsMeter({required this.cents});

  final double cents;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140);
    final position =
        cents.clamp(-_meterRangeCents, _meterRangeCents) / _meterRangeCents;

    return SizedBox(
      height: 14,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Container(
                width:
                    constraints.maxWidth * tuningInTuneCents / _meterRangeCents,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Container(
                width: 2,
                height: 14,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
              AnimatedAlign(
                duration: duration,
                curve: Curves.easeOut,
                alignment: Alignment(position, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.onSurface,
                  ),
                  child: const SizedBox.square(dimension: 12),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
