import 'dart:math' as math;

/// Abklingzeit der Grundschwingung in Sekunden: In dieser Zeit fällt die
/// Amplitude auf etwa 37 %. Tiefe Gabeln schwingen länger nach als hohe.
double tuningForkDecaySeconds(double frequencyHz) =>
    (1.15 * math.pow(440 / frequencyHz, 0.16)).clamp(0.8, 1.5).toDouble();

/// Wie schnell die Zinken in der Zeitlupe der Animation schwingen, in Hz.
///
/// Die echten Schwingungen mit hunderten Hertz sind für das Auge zu schnell.
/// Gezeigt wird deshalb eine Zeitlupe, die mit der Tonhöhe nur leicht
/// schneller wird, damit tiefe und hohe Gabeln unterschiedlich wirken.
double tuningForkVisualFrequencyHz(double frequencyHz) =>
    (_visualReferenceHz * math.pow(frequencyHz / 440, 0.2))
        .clamp(7.0, 15.0)
        .toDouble();

const _visualReferenceHz = 11.0;

/// Lautstärke (0 bis 1) für einen Anschlag der Stärke [intensity] (0 bis 1).
///
/// Ein kaum erkannter Stoß klingt leise, aber hörbar, ein kräftiger Anschlag
/// erreicht die volle Lautstärke. Der Verlauf ist bewusst steil, damit man den
/// Unterschied zwischen leicht und fest deutlich hört.
double tuningForkStrikeLevel(double intensity) =>
    _quietestStrikeLevel +
    (1 - _quietestStrikeLevel) *
        math.pow(intensity.clamp(0.0, 1.0), _strikeLevelCurve);

const _quietestStrikeLevel = 0.22;
const _strikeLevelCurve = 0.85;

/// Ein Anschlag der Stimmgabel mit seiner Stärke, für Schlag und Schallwellen
/// der Animation.
class TuningForkImpact {
  const TuningForkImpact({required this.at, required this.level});

  /// Zeitpunkt des Anschlags.
  final Duration at;

  /// Stärke des Anschlags von 0 bis 1.
  final double level;
}

/// Ein Zeitpunkt, an dem die Zinken nach außen am weitesten ausschlagen und
/// dabei eine Schallwelle abgeben.
class TuningForkWavefront {
  const TuningForkWavefront({required this.at, required this.level});

  /// Zeitpunkt, zu dem die Welle die Gabel verlässt.
  final Duration at;

  /// Lautstärke der Gabel zu diesem Zeitpunkt von 0 bis 1.
  final double level;
}

/// Schwingungszustand der Stimmgabel.
///
/// Der Zustand bestimmt zugleich, wie laut die Gabel noch klingt und wie weit
/// ihre Zinken noch ausschlagen: Je lauter der Klang, desto größer der
/// Ausschlag.
///
/// Wie bei einer echten Gabel bringt jeder weitere Anschlag zusätzliche
/// Schwingungsenergie ein. Zwei Anschläge hintereinander klingen daher lauter
/// als einer, und die Zinken schwingen dabei ohne Sprung weiter. Ein deutlich
/// schwächerer Stoß geht im Klang unter.
///
/// Jeder Anschlag beginnt einen neuen Abschnitt der Schwingung. Alle Abfragen
/// gelten für beliebige Zeitpunkte der letzten Sekunden, auch für solche vor
/// einem späteren Anschlag. So lassen sich Bewegungsunschärfe und bereits
/// abgegebene Schallwellen genau zeichnen.
class TuningForkResonance {
  /// Anschläge unter diesem Anteil der Restlautstärke gehen im Klang unter.
  static const _absorbedRatio = 0.35;

  /// Wie lange vergangene Anschläge für die Animation erhalten bleiben.
  static const _memory = Duration(seconds: 2);
  static const _maxSegments = 16;

  /// Phase, in der die Zinken nach außen am weitesten ausgelenkt sind.
  static const _outermostPhase = 1.5 * math.pi;

  final _segments = <_Segment>[];

  /// Wie schnell die Zinken in der Zeitlupe schwingen, in Hz.
  double get visualFrequencyHz =>
      _segments.isEmpty ? _visualReferenceHz : _segments.last.visualHz;

  /// Restlautstärke zum Zeitpunkt [at], von 0 bis 1.
  double levelAt(Duration at) => _segmentAt(at)?.levelAt(at) ?? 0;

  /// Ausschlag der Zinken zum Zeitpunkt [at], von -1 bis 1. Positive Werte
  /// stehen für Zinken, die sich aufeinander zu bewegen.
  double displacementAt(Duration at) => _segmentAt(at)?.displacementAt(at) ?? 0;

  /// Schwingungsphase der Zeitlupe zum Zeitpunkt [at] im Bogenmaß.
  double visualPhaseAt(Duration at) => _segmentAt(at)?.phaseAt(at) ?? 0;

  /// Die Anschläge seit [since], ältester zuerst.
  List<TuningForkImpact> impactsSince(Duration since) => [
    for (final segment in _segments)
      if (segment.start >= since)
        TuningForkImpact(at: segment.start, level: segment.strikeLevel),
  ];

  /// Die Schallwellen zwischen [from] und [to], älteste zuerst.
  ///
  /// Pro Schwingung gibt die Gabel eine Welle ab, und zwar wenn die Zinken
  /// nach außen am weitesten ausschlagen.
  List<TuningForkWavefront> wavefronts({
    required Duration from,
    required Duration to,
  }) {
    final result = <TuningForkWavefront>[];
    for (var i = 0; i < _segments.length; i++) {
      final segment = _segments[i];
      final end = i + 1 < _segments.length ? _segments[i + 1].start : null;
      final first = from > segment.start ? from : segment.start;
      final angularSpeed = 2 * math.pi * segment.visualHz;

      // Die erste Phase nach dem Beginn des Fensters, die ganz außen liegt.
      final phaseAtFirst = segment.phaseAt(first);
      var cycle = ((phaseAtFirst - _outermostPhase) / (2 * math.pi)).ceil();
      while (true) {
        final phase = _outermostPhase + 2 * math.pi * cycle;
        final at =
            segment.start +
            Duration(
              microseconds:
                  ((phase - segment.phase) /
                          angularSpeed *
                          Duration.microsecondsPerSecond)
                      .round(),
            );
        if (at > to || (end != null && at >= end)) break;
        if (at >= first) {
          result.add(TuningForkWavefront(at: at, level: segment.levelAt(at)));
        }
        cycle++;
      }
    }
    return result;
  }

  /// Ob die Gabel zum Zeitpunkt [at] noch sichtbar schwingt.
  bool isVibratingAt(Duration at, {double visibleLevel = 0.004}) =>
      levelAt(at) > visibleLevel;

  /// Schlägt die Gabel mit der Lautstärke [level] an.
  ///
  /// Liefert die Lautstärke des neuen Klangs oder `null`, wenn der Anschlag im
  /// noch klingenden Ton untergeht.
  double? strike({
    required double frequency,
    required double level,
    required Duration at,
  }) {
    if (!(level > 0)) return null;
    final last = _segments.isEmpty ? null : _segments.last;
    // Die Zeit läuft nur vorwärts.
    final time = last != null && at < last.start ? last.start : at;
    final current = last?.frequency == frequency ? last : null;
    final remaining = current?.levelAt(time) ?? 0.0;
    if (level < remaining * _absorbedRatio) return null;

    // Unabhängige Schwingungen addieren sich in der Energie, nicht in der
    // Amplitude. Mehr als die volle Auslenkung gibt die Gabel nicht her.
    final combined = math.min(
      1.0,
      math.sqrt(remaining * remaining + level * level),
    );

    // Die Zinken springen nicht: Ihre Lage bleibt erhalten, nur die Amplitude
    // wächst. Auch die Bewegungsrichtung bleibt, daher der zweite Zweig.
    var phase = 0.0;
    if (current != null && remaining > 0) {
      phase = math.asin(
        (current.displacementAt(time) / combined).clamp(-1.0, 1.0),
      );
      if (math.cos(current.phaseAt(time)) < 0) phase = math.pi - phase;
    }

    if (current == null) _segments.clear();
    _segments.add(
      _Segment(
        start: time,
        frequency: frequency,
        strikeLevel: level,
        level: combined,
        phase: phase,
      ),
    );
    _forgetOldSegments(time);
    return combined;
  }

  /// Wie lange die Gabel ab [at] noch lauter als [level] klingt.
  Duration audibleAbove(double level, Duration at) {
    final current = levelAt(at);
    if (level <= 0 || current <= level) return Duration.zero;
    final seconds = _segments.last.decaySeconds * math.log(current / level);
    return Duration(
      microseconds: (seconds * Duration.microsecondsPerSecond).round(),
    );
  }

  /// Die Gabel ist verklungen.
  void silence() => _segments.clear();

  /// Der Abschnitt, in dem die Gabel zum Zeitpunkt [at] schwingt.
  _Segment? _segmentAt(Duration at) {
    for (var i = _segments.length - 1; i >= 0; i--) {
      if (_segments[i].start <= at) return _segments[i];
    }
    return null;
  }

  void _forgetOldSegments(Duration now) {
    // Der neue Abschnitt trägt die Energie der alten bereits in sich. Ein
    // Abschnitt wird aber erst vergessen, wenn sein Nachfolger lange genug
    // zurückliegt: Bis dahin brauchen Wellen und Unschärfe ihn noch.
    for (var i = _segments.length - 2; i >= 0; i--) {
      if (now - _segments[i + 1].start > _memory) _segments.removeAt(i);
    }
    if (_segments.length > _maxSegments) {
      _segments.removeRange(0, _segments.length - _maxSegments);
    }
  }
}

/// Ein Abschnitt der Schwingung zwischen zwei Anschlägen: eine abklingende
/// Sinusschwingung ab [start].
class _Segment {
  _Segment({
    required this.start,
    required this.frequency,
    required this.strikeLevel,
    required this.level,
    required this.phase,
  }) : decaySeconds = tuningForkDecaySeconds(frequency),
       visualHz = tuningForkVisualFrequencyHz(frequency);

  final Duration start;
  final double frequency;

  /// Stärke des Anschlags, der den Abschnitt begann.
  final double strikeLevel;

  /// Lautstärke zu Beginn des Abschnitts, inklusive des Nachklangs davor.
  final double level;

  /// Schwingungsphase zu Beginn des Abschnitts.
  final double phase;
  final double decaySeconds;
  final double visualHz;

  double _secondsSince(Duration at) =>
      math.max(0, (at - start).inMicroseconds) / Duration.microsecondsPerSecond;

  double levelAt(Duration at) =>
      level * math.exp(-_secondsSince(at) / decaySeconds);

  double phaseAt(Duration at) =>
      phase + 2 * math.pi * visualHz * _secondsSince(at);

  double displacementAt(Duration at) => levelAt(at) * math.sin(phaseAt(at));
}
