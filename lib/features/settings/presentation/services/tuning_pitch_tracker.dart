import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pitch_detector_dart/pitch_detector.dart';

/// Wandelt Mikrofon-Rohdaten in die Frequenz der Singstimme um.
///
/// Leise Blöcke und unplausible Ergebnisse werden verworfen. Der Median
/// begrenzt den Einfluss von Ausreißern, und der Mittelwert seiner Umgebung
/// dämpft Vibrato. Bleibt die Stimme eine Weile aus, meldet der Tracker `null`.
class TuningPitchTracker {
  TuningPitchTracker({
    this.sampleRate = PitchDetector.DEFAULT_SAMPLE_RATE,
    this.blockSize = PitchDetector.DEFAULT_BUFFER_SIZE,
    this.minimumLevel = 0.005,
    this.minimumFrequency = 60,
    this.maximumFrequency = 2100,
    this.smoothingWindow = 9,
    this.silenceTimeout = const Duration(milliseconds: 600),
  }) : _pitchDetector = PitchDetector(
         audioSampleRate: sampleRate.toDouble(),
         bufferSize: blockSize,
       );

  /// Abtastrate der Rohdaten in Hz.
  final int sampleRate;

  /// Abtastwerte je Analyse; 2048 bei 44,1 kHz sind gut 46 ms.
  final int blockSize;

  /// Mindestpegel als Effektivwert (Vollaussteuerung = 1), etwa -46 dBFS.
  /// Leisere Blöcke gelten als Stille, damit Raumrauschen nichts anzeigt.
  final double minimumLevel;

  /// Frequenzbereich, der für Stimmen in Frage kommt, in Hz.
  final double minimumFrequency;
  final double maximumFrequency;

  /// Anzahl der Messungen, die in die Glättung einfließen.
  final int smoothingWindow;

  /// Nach so langer Stille gilt der Ton als beendet.
  final Duration silenceTimeout;

  final PitchDetector _pitchDetector;
  final _recent = <double>[];
  int _silentBlocks = 0;
  bool _hasVoice = false;

  /// Zerlegt PCM16-Rohdaten (mono, little endian) in Blöcke und liefert je
  /// Block mit Stimme die geglättete Frequenz sowie `null`, sobald die Stimme
  /// verstummt ist.
  ///
  /// Abbestellen wirkt sofort, auch während Stille. Mit einer `await for`-
  /// Schleife würde es bis zum nächsten Ergebnis warten, das bei Stille nie
  /// kommt.
  Stream<double?> track(Stream<Uint8List> pcm16) {
    final blockBytes = blockSize * 2;
    final pending = BytesBuilder(copy: false);
    return pcm16.asyncExpand((chunk) async* {
      pending.add(chunk);
      if (pending.length < blockBytes) return;

      final bytes = pending.takeBytes();
      var offset = 0;
      for (; offset + blockBytes <= bytes.length; offset += blockBytes) {
        final update = await _analyze(
          Uint8List.sublistView(bytes, offset, offset + blockBytes),
        );
        if (update != null) yield update.frequency;
      }
      if (offset < bytes.length) {
        pending.add(Uint8List.sublistView(bytes, offset));
      }
    });
  }

  /// Vergisst die bisherigen Messungen.
  void reset() {
    _recent.clear();
    _silentBlocks = 0;
    _hasVoice = false;
  }

  /// Liefert eine neue Anzeige oder `null`, wenn sich nichts ändert.
  Future<({double? frequency})?> _analyze(Uint8List block) async {
    final frequency = await _voiceFrequency(pcm16ToSamples(block));
    if (frequency == null) {
      _silentBlocks++;
      if (!_hasVoice || _silentBlocks < _silenceBlocks) return null;
      reset();
      return (frequency: null);
    }

    _silentBlocks = 0;
    _hasVoice = true;
    _recent.add(frequency);
    if (_recent.length > smoothingWindow) _recent.removeAt(0);
    return (frequency: _smoothedFrequency(_recent));
  }

  Future<double?> _voiceFrequency(Float64List samples) async {
    if (rootMeanSquare(samples) < minimumLevel) return null;
    final result = await _pitchDetector.getPitchFromFloatBuffer(samples);
    if (!result.pitched) return null;
    final pitch = result.pitch;
    return pitch >= minimumFrequency && pitch <= maximumFrequency
        ? pitch
        : null;
  }

  int get _silenceBlocks =>
      (silenceTimeout.inMicroseconds *
              sampleRate /
              Duration.microsecondsPerSecond /
              blockSize)
          .ceil();

  static double _smoothedFrequency(List<double> values) {
    final sorted = [...values]..sort();
    final middle = sorted.length ~/ 2;
    final median = sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;

    // Knapp unter einem Halbton: Kleine Schwankungen ausmitteln, ohne
    // Messungen eines bisherigen Tons über einen Tonwechsel mitzuschleppen.
    const nearbyRatio = 1.05;
    final lower = median / nearbyRatio;
    final upper = median * nearbyRatio;
    var sum = 0.0;
    var count = 0;
    for (final frequency in sorted) {
      if (frequency >= lower && frequency <= upper) {
        sum += frequency;
        count++;
      }
    }
    return count == 0 ? median : sum / count;
  }
}

/// Wandelt PCM16-Rohdaten (little endian) in Abtastwerte von -1 bis 1 um.
///
/// Die Erweiterung aus pitch_detector_dart wertet nur das niederwertige Byte
/// aus und liefert damit kein brauchbares Signal.
Float64List pcm16ToSamples(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final samples = Float64List(bytes.lengthInBytes ~/ 2);
  for (var i = 0; i < samples.length; i++) {
    samples[i] = data.getInt16(i * 2, Endian.little) / 32768;
  }
  return samples;
}

/// Effektivwert der Abtastwerte.
double rootMeanSquare(List<double> samples) {
  if (samples.isEmpty) return 0;
  var sum = 0.0;
  for (final sample in samples) {
    sum += sample * sample;
  }
  return math.sqrt(sum / samples.length);
}
