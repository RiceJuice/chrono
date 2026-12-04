import 'dart:math' as math;

/// Abklingzeit der Grundschwingung in Sekunden: In dieser Zeit fällt die
/// Amplitude auf etwa 37 %. Tiefe Gabeln schwingen länger nach als hohe.
double tuningForkDecaySeconds(double frequencyHz) =>
    (1.15 * math.pow(440 / frequencyHz, 0.16)).clamp(0.8, 1.5).toDouble();

/// Lautstärke (0 bis 1) für einen Anschlag der Stärke [intensity] (0 bis 1).
///
/// Auch ein leichter Anschlag bleibt deutlich hörbar, ein kräftiger klingt voll.
double tuningForkStrikeLevel(double intensity) =>
    _minimumStrikeLevel +
    (1 - _minimumStrikeLevel) * math.sqrt(intensity.clamp(0.0, 1.0));

const _minimumStrikeLevel = 0.4;

/// Wie laut die Stimmgabel gerade noch nachklingt.
///
/// Wie bei einer echten Gabel wird ein klingender Ton durch einen weiteren
/// Anschlag nicht leiser, und ein deutlich schwächerer Stoß geht im Klang
/// unter.
class TuningForkResonance {
  /// Anschläge unter diesem Anteil der Restlautstärke gehen im Klang unter.
  static const _maskingRatio = 0.5;

  double _level = 0;
  double _decaySeconds = 1;
  Duration _struckAt = Duration.zero;
  double? _frequency;

  /// Restlautstärke zum Zeitpunkt [at].
  double levelAt(Duration at) {
    if (_level == 0) return 0;
    final elapsed = math.max(0, (at - _struckAt).inMicroseconds);
    return _level *
        math.exp(-elapsed / Duration.microsecondsPerSecond / _decaySeconds);
  }

  /// Schlägt die Gabel mit der Lautstärke [level] an.
  ///
  /// Liefert die Lautstärke des neuen Klangs oder `null`, wenn der Anschlag im
  /// noch klingenden Ton untergeht.
  double? strike({
    required double frequency,
    required double level,
    required Duration at,
  }) {
    final remaining = frequency == _frequency ? levelAt(at) : 0.0;
    if (level < remaining * _maskingRatio) return null;

    _frequency = frequency;
    _decaySeconds = tuningForkDecaySeconds(frequency);
    _level = math.max(level, remaining);
    _struckAt = at;
    return _level;
  }

  /// Wie lange die Gabel ab [at] noch lauter als [level] klingt.
  Duration audibleAbove(double level, Duration at) {
    final current = levelAt(at);
    if (level <= 0 || current <= level) return Duration.zero;
    final seconds = _decaySeconds * math.log(current / level);
    return Duration(
      microseconds: (seconds * Duration.microsecondsPerSecond).round(),
    );
  }

  /// Die Gabel ist verklungen.
  void silence() {
    _level = 0;
    _frequency = null;
  }
}
