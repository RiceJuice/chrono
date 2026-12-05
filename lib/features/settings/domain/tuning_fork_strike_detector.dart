import 'dart:math' as math;

/// Normalfallbeschleunigung zum Umrechnen von m/s² in g.
const _standardGravity = 9.80665;

/// Ein Messwert des Beschleunigungssensors, inklusive Schwerkraft.
class AccelerationSample {
  const AccelerationSample({
    required this.timestamp,
    required this.x,
    required this.y,
    required this.z,
  });

  /// Messzeitpunkt des Sensors. Ausgewertet werden nur Abstände zwischen
  /// Messwerten, der Bezugspunkt ist beliebig.
  final Duration timestamp;

  /// Beschleunigung je Achse in m/s².
  final double x;
  final double y;
  final double z;
}

/// Ein erkannter Anschlag des Handys.
class TuningForkStrike {
  const TuningForkStrike({
    required this.timestamp,
    required this.strength,
    required this.intensity,
  });

  /// Sensorzeit, zu der der Aufprall begann.
  final Duration timestamp;

  /// Größte Abweichung vom Bewegungsverlauf vor dem Aufprall, in g.
  final double strength;

  /// Anschlagstärke von 0 (gerade eben erkannt) bis 1 (kräftig).
  final double intensity;
}

/// Erkennt, wann das Handy wie eine Stimmgabel angeschlagen wird.
///
/// Ein Anschlag ist ein kurzer, harter Ruck: Die Beschleunigung weicht
/// schlagartig von dem Verlauf ab, den die vorherigen Messwerte erwarten
/// lassen. Gleichmäßige Bewegungen wie Schwenken, Drehen, Gehen oder selbst
/// kräftiges Schütteln folgen diesem Verlauf und lösen nichts aus.
///
/// Je Messwert:
/// 1. Aus zwei vorherigen Messwerten (etwa 10 ms Abstand) wird der erwartete
///    Wert linear fortgeschrieben. Die Abweichung davon ist der Ruck. Die
///    Schwerkraft fällt dabei von selbst heraus.
/// 2. Ein Ruck über der Auslöseschwelle startet die Prüfung. Gemessen wird
///    gegen den Verlauf vor Beginn des Ereignisses, also vor den ersten
///    unruhigen Messwerten. So zählt ein über mehrere Messwerte verteilter
///    Aufprall voll, während das Zurückfedern nach einem kleinen Stoß nicht
///    künstlich groß wirkt.
/// 3. Erreicht die größte Abweichung im kurzen Bestätigungsfenster die
///    Anschlagstärke, wird ein Anschlag gemeldet. Danach ruht die Erkennung
///    kurz, damit Abprallen und Nachschwingen nicht erneut auslösen. Die Ruhe
///    ist kürzer als der Abstand zweier bewusster Klopfer: Wie eine echte
///    Stimmgabel lässt sich das Handy zweimal hintereinander anschlagen.
///
/// Eine gleitende Grundunruhe hebt die Auslöseschwelle an, solange das Handy
/// ohnehin stark bewegt wird.
class TuningForkStrikeDetector {
  TuningForkStrikeDetector({
    this.onsetThreshold = 0.8,
    this.strikeThreshold = 1.4,
    this.fullStrength = 6.0,
    this.confirmationWindow = const Duration(milliseconds: 20),
    this.refractoryPeriod = const Duration(milliseconds: 150),
    this.predictionStep = const Duration(milliseconds: 7),
    this.maxSampleGap = const Duration(milliseconds: 100),
    this.restlessnessTimeConstant = const Duration(milliseconds: 500),
    this.restlessnessFactor = 4,
  }) : assert(onsetThreshold > 0),
       assert(strikeThreshold >= onsetThreshold),
       assert(fullStrength > strikeThreshold);

  /// Mindestruck in g, ab dem ein möglicher Anschlag geprüft wird.
  final double onsetThreshold;

  /// Mindeststärke in g, ab der ein Anschlag als solcher gilt.
  final double strikeThreshold;

  /// Stärke in g, die der vollen Intensität entspricht. Der Abstand zur
  /// Erkennungsschwelle lässt auch bei kräftigeren Anschlägen Abstufungen zu.
  final double fullStrength;

  /// Zeitspanne nach Beginn des Aufpralls, in der dessen Stärke gemessen wird.
  final Duration confirmationWindow;

  /// Ruhezeit nach einem Anschlag, gemessen ab Beginn des Aufpralls. Das
  /// Abprallen des Handys ist nach etwa 100 ms vorbei; ein bewusster zweiter
  /// Klopfer folgt frühestens nach rund 170 ms.
  final Duration refractoryPeriod;

  /// Mindestabstand der Messwerte, aus denen der Verlauf fortgeschrieben wird.
  /// Hält die Erkennung bei höheren Abtastraten gleich empfindlich.
  final Duration predictionStep;

  /// Größere Lücken zwischen Messwerten setzen den Verlauf zurück.
  final Duration maxSampleGap;

  /// Trägheit der Grundunruhe.
  final Duration restlessnessTimeConstant;

  /// Wie weit der Ruck über der Grundunruhe liegen muss.
  final double restlessnessFactor;

  /// Ab diesem Anteil der Auslöseschwelle gilt ein Messwert als unruhig und
  /// gehört womöglich schon zum Aufprall.
  static const _calmRatio = 0.15;

  /// So weit reicht die Suche nach dem Beginn eines Aufpralls zurück.
  static const _maxRiseTime = Duration(milliseconds: 30);

  /// Reicht für zwei Messwerte im Abstand von [predictionStep] und die Suche
  /// nach dem Beginn, auch bei niedriger Abtastrate.
  static const _historySpan = Duration(milliseconds: 100);

  final _history = <_Reading>[];
  _StrikeCandidate? _candidate;
  Duration? _quietUntil;
  double _restlessness = 0;

  /// Verarbeitet einen Messwert und liefert einen Anschlag, sobald einer
  /// bestätigt ist.
  TuningForkStrike? add(AccelerationSample sample) {
    if (!sample.x.isFinite || !sample.y.isFinite || !sample.z.isFinite) {
      return null;
    }
    final time = sample.timestamp;
    final elapsed = _history.isEmpty ? null : time - _history.last.time;
    if (elapsed != null) {
      // Doppelte oder rückwärts laufende Zeitstempel tragen nichts bei.
      if (elapsed <= Duration.zero) return null;
      if (elapsed > maxSampleGap) {
        _history.clear();
        _candidate = null;
      }
    }

    final value = _Vector(sample.x, sample.y, sample.z) / _standardGravity;
    final trend = _trendBefore(time);
    final jolt = trend == null ? null : (value - trend.valueAt(time)).length;
    final reading = _Reading(time, value, trend: trend, jolt: jolt);
    _remember(reading);
    if (trend == null || jolt == null || elapsed == null) return null;

    final candidate = _candidate;
    if (candidate != null) {
      candidate.measure(reading);
      return _finishIfConfirmed(candidate, time);
    }

    final quietUntil = _quietUntil;
    if (quietUntil != null && time < quietUntil) return null;

    final threshold = math.max(
      onsetThreshold,
      _restlessness * restlessnessFactor,
    );
    if (jolt >= threshold) {
      final start = _eventStart(trend, calmLimit: threshold * _calmRatio);
      final started = _StrikeCandidate(onset: start.time, trend: start.trend);
      for (final earlier in _history) {
        if (earlier.time >= start.time) started.measure(earlier);
      }
      _candidate = started;
      return _finishIfConfirmed(started, time);
    }

    _updateRestlessness(jolt, elapsed);
    return null;
  }

  /// Vergisst alle bisherigen Messwerte, etwa nach einer Pause.
  void reset() {
    _history.clear();
    _candidate = null;
    _quietUntil = null;
    _restlessness = 0;
  }

  TuningForkStrike? _finishIfConfirmed(
    _StrikeCandidate candidate,
    Duration now,
  ) {
    if (now - candidate.onset < confirmationWindow) return null;

    _candidate = null;
    if (candidate.strength < strikeThreshold) return null;

    _quietUntil = candidate.onset + refractoryPeriod;
    return TuningForkStrike(
      timestamp: candidate.onset,
      strength: candidate.strength,
      intensity: _intensityFor(candidate.strength),
    );
  }

  /// Lautstärke wird logarithmisch empfunden, daher die logarithmische Skala.
  double _intensityFor(double strength) {
    final intensity =
        math.log(strength / strikeThreshold) /
        math.log(fullStrength / strikeThreshold);
    return intensity.clamp(0.0, 1.0);
  }

  /// Beginn der unruhigen Folge, die mit dem jüngsten Messwert endet, samt
  /// dem Verlauf, den die ruhigen Messwerte davor erwarten ließen.
  ({Duration time, _Trend trend}) _eventStart(
    _Trend latestTrend, {
    required double calmLimit,
  }) {
    final latestTime = _history.last.time;
    var start = (time: latestTime, trend: latestTrend);
    for (var i = _history.length - 2; i >= 0; i--) {
      final reading = _history[i];
      final jolt = reading.jolt;
      final trend = reading.trend;
      if (jolt == null || trend == null || jolt < calmLimit) break;
      if (latestTime - reading.time > _maxRiseTime) break;
      start = (time: reading.time, trend: trend);
    }
    return start;
  }

  /// Bewegungsverlauf aus den beiden jüngsten Messwerten vor [time], die
  /// mindestens [predictionStep] auseinanderliegen.
  _Trend? _trendBefore(Duration time) {
    final latest = _latestAtOrBefore(time - predictionStep);
    if (latest == null) return null;
    final earlier = _latestAtOrBefore(latest.time - predictionStep);
    if (earlier == null) return null;
    return _Trend(earlier, latest);
  }

  _Reading? _latestAtOrBefore(Duration time) {
    for (var i = _history.length - 1; i >= 0; i--) {
      if (_history[i].time <= time) return _history[i];
    }
    return null;
  }

  void _remember(_Reading reading) {
    _history.add(reading);
    final horizon = reading.time - _historySpan;
    while (_history.length > 3 && _history.first.time < horizon) {
      _history.removeAt(0);
    }
  }

  /// Ausreißer werden gekappt, damit einzelne Stöße die Schwelle nicht
  /// dauerhaft anheben.
  void _updateRestlessness(double jolt, Duration elapsed) {
    final weight =
        1 -
        math.exp(
          -elapsed.inMicroseconds / restlessnessTimeConstant.inMicroseconds,
        );
    _restlessness += weight * (math.min(jolt, onsetThreshold) - _restlessness);
  }
}

class _Reading {
  const _Reading(this.time, this.value, {this.trend, this.jolt});

  final Duration time;

  /// Beschleunigung in g.
  final _Vector value;

  /// Erwarteter Verlauf zu diesem Zeitpunkt; fehlt in der Anlaufphase.
  final _Trend? trend;

  /// Abweichung von [trend] in g.
  final double? jolt;
}

/// Linear fortgeschriebener Bewegungsverlauf zwischen zwei Messwerten.
class _Trend {
  _Trend(_Reading earlier, this._latest)
    : _step = _latest.time - earlier.time,
      _slopePerMicrosecond =
          (_latest.value - earlier.value) /
          (_latest.time - earlier.time).inMicroseconds.toDouble();

  final _Reading _latest;
  final Duration _step;
  final _Vector _slopePerMicrosecond;

  /// Erwarteter Wert zum Zeitpunkt [time].
  _Vector valueAt(Duration time) => _extrapolate(time - _latest.time);

  /// Wie [valueAt], schreibt die Steigung aber höchstens einen Messabstand
  /// weit fort. Über das ganze Bestätigungsfenster fortgeschrieben, würde
  /// schon eine leichte Steigung zu Beginn eines Stoßes dessen Stärke
  /// übertreiben.
  _Vector heldValueAt(Duration time) {
    final ahead = time - _latest.time;
    return _extrapolate(ahead > _step ? _step : ahead);
  }

  _Vector _extrapolate(Duration ahead) =>
      _latest.value + _slopePerMicrosecond * ahead.inMicroseconds.toDouble();
}

class _StrikeCandidate {
  _StrikeCandidate({required this.onset, required this.trend});

  final Duration onset;

  /// Verlauf vor dem Aufprall, an dem die Stärke gemessen wird.
  final _Trend trend;
  double strength = 0;

  void measure(_Reading reading) {
    final deviation = (reading.value - trend.heldValueAt(reading.time)).length;
    strength = math.max(strength, deviation);
  }
}

class _Vector {
  const _Vector(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  _Vector operator +(_Vector other) =>
      _Vector(x + other.x, y + other.y, z + other.z);

  _Vector operator -(_Vector other) =>
      _Vector(x - other.x, y - other.y, z - other.z);

  _Vector operator *(double factor) =>
      _Vector(x * factor, y * factor, z * factor);

  _Vector operator /(double divisor) =>
      _Vector(x / divisor, y / divisor, z / divisor);

  double get length => math.sqrt(x * x + y * y + z * z);
}
