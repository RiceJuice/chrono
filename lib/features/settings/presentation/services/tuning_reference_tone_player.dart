import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:flutter/foundation.dart';

/// Eine Wiedergabespur für den Ton der Stimmgabel.
///
/// Kapselt den Audio-Player, damit sich das Zusammenspiel mehrerer Spuren ohne
/// Plattform testen lässt.
abstract class TuningToneVoice {
  /// Lädt den Ton und hält die Spur am Anfang bereit.
  Future<void> load(Uint8List wave);

  Future<void> setVolume(double volume);

  /// Spielt den Ton von Anfang an.
  Future<void> start();

  /// Hält an und spult zurück an den Anfang.
  Future<void> stop();

  /// Meldet, wenn der Ton bis zum Ende gespielt wurde.
  Stream<void> get onComplete;

  Future<void> dispose();
}

class AudioPlayersToneVoice implements TuningToneVoice {
  AudioPlayersToneVoice([AudioPlayer? player])
    : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> load(Uint8List wave) async {
    await _player.setAudioContext(
      AudioContextConfig(
        route: AudioContextConfigRoute.speaker,
        respectSilence: false,
      ).build(),
    );
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setSource(BytesSource(wave, mimeType: 'audio/wav'));
  }

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> start() => _player.resume();

  @override
  Future<void> stop() => _player.stop();

  @override
  Stream<void> get onComplete => _player.onPlayerComplete;

  @override
  Future<void> dispose() => _player.dispose();
}

/// Spielt den Klang der angeschlagenen Stimmgabel.
///
/// Zwei Stimmen wechseln sich ab. Schlägt man die Gabel erneut an, setzt die
/// zweite Stimme sofort ein, während die erste kurz ausblendet. So gibt es
/// beim zweiten Anschlag weder eine Lücke noch einen harten Schnitt.
class TuningReferenceTonePlayer {
  TuningReferenceTonePlayer({
    TuningToneVoice Function()? createVoice,
    Future<Uint8List> Function(double frequency)? renderWave,
  }) : _renderWave = renderWave ?? _renderInBackground,
       _voices = [
         for (var i = 0; i < _voiceCount; i++)
           _Voice((createVoice ?? AudioPlayersToneVoice.new)()),
       ];

  /// Länge des vorberechneten Klangs.
  static const waveDuration = Duration(seconds: 5);

  static const _voiceCount = 2;
  static const _fadeDuration = Duration(milliseconds: 120);
  static const _fadeSteps = 6;
  static const _handoverDuration = Duration(milliseconds: 24);
  static const _handoverSteps = 3;

  final Future<Uint8List> Function(double frequency) _renderWave;
  final List<_Voice> _voices;

  Timer? _fallback;
  VoidCallback? _finishPlayback;
  Future<void> _pending = Future.value();
  Uint8List? _wave;
  double? _waveFrequency;
  int _activeIndex = -1;
  int _generation = 0;
  int _requests = 0;
  int _stopGeneration = 0;
  bool _disposed = false;

  /// Lädt den Ton für [frequency] vor, damit der nächste Anschlag ohne
  /// Verzögerung klingt. Ein klingender Ton wird dabei nicht unterbrochen.
  ///
  /// Schlägt das Vorladen fehl, lädt der nächste Anschlag selbst und meldet
  /// den Fehler dort.
  Future<void> prepare(double frequency) {
    if (_disposed) return Future.value();
    return _serialized(() async {
      if (_disposed || _voices.any((voice) => voice.sounding)) return;
      await _load(frequency);
    }).catchError((Object _) {});
  }

  /// Spielt den Ton für [frequency] mit der Lautstärke [volume] (0 bis 1).
  ///
  /// Klingt die Gabel noch, setzt der neue Klang nahtlos ein. [onComplete]
  /// meldet, wenn der Klang des letzten Anschlags beendet ist.
  Future<void> play(
    double frequency, {
    double volume = 1,
    required VoidCallback onComplete,
  }) {
    if (_disposed) return Future.value();
    _requests++;
    final level = volume.clamp(0.0, 1.0).toDouble();
    final stopGeneration = _stopGeneration;
    return _serialized(
      () => _play(frequency, level, onComplete, stopGeneration),
    );
  }

  /// Hält alle Spuren an und verwirft Anschläge, die noch vorbereitet werden.
  Future<void> stop() {
    if (_disposed) return Future.value();
    _stopGeneration++;
    _generation++;
    _requests++;
    _clearCompletion();
    return _serialized(() async {
      await Future.wait(_voices.map(_silence));
    });
  }

  /// Lässt einen klingenden Ton rasch ausklingen und meldet ihn als beendet.
  /// Ein neuer Anschlag unterbricht das Ausklingen sofort.
  Future<void> fadeOut() {
    if (_disposed) return Future.value();
    final request = _requests;
    return _serialized(() => _fadeOut(request));
  }

  _Voice? get _active =>
      _activeIndex < 0 ? null : _voices[_activeIndex % _voices.length];

  Future<void> _play(
    double frequency,
    double volume,
    VoidCallback onComplete,
    int stopGeneration,
  ) async {
    if (_disposed || stopGeneration != _stopGeneration) return;
    await _load(frequency);
    if (_disposed || stopGeneration != _stopGeneration) return;

    final previous = _active;
    final index = (_activeIndex + 1) % _voices.length;
    final next = _voices[index];
    // Ein noch laufender Übergang oder ein zweiter laufender Klang weicht
    // sofort, damit die Stimme frei ist.
    await _silence(next);
    if (!next.armed) {
      await next.voice.stop();
      next.armed = true;
    }
    if (_disposed || stopGeneration != _stopGeneration) return;

    _clearCompletion();
    final generation = ++_generation;
    var completed = false;
    void finish() {
      if (completed || _disposed || generation != _generation) return;
      completed = true;
      _fallback?.cancel();
      _fallback = null;
      _finishPlayback = null;
      if (next.sounding) {
        next.sounding = false;
        unawaited(_serialized(() => _rewind(next)).catchError((Object _) {}));
      }
      onComplete();
    }

    _finishPlayback = finish;
    next
      ..volume = volume
      ..sounding = true
      ..armed = false
      ..completion = next.voice.onComplete.listen((_) => finish());
    try {
      await next.voice.setVolume(volume);
      if (_disposed || stopGeneration != _stopGeneration) return;
      await next.voice.start();
    } catch (_) {
      next.sounding = false;
      _clearCompletion();
      // Der Anschlag gilt als gescheitert; ein noch klingender Vorgänger
      // würde sonst ohne Meldung und ohne Ende weiterlaufen.
      if (previous != null && !identical(previous, next)) {
        await _silence(previous).catchError((Object _) {});
      }
      rethrow;
    }

    if (_disposed || stopGeneration != _stopGeneration) return;
    _activeIndex = index;
    if (previous != null && !identical(previous, next) && previous.sounding) {
      _handOver(previous);
    }
    if (!completed && !_disposed && generation == _generation) {
      _fallback = Timer(
        waveDuration + const Duration(milliseconds: 250),
        finish,
      );
    }
  }

  Future<void> _fadeOut(int request) async {
    final finish = _finishPlayback;
    final voice = _active;
    if (finish == null || voice == null || !voice.sounding) return;

    for (var step = _fadeSteps - 1; step >= 0; step--) {
      await Future<void>.delayed(_fadeDuration ~/ _fadeSteps);
      // Ein neuer Anschlag übernimmt sofort.
      if (_disposed || request != _requests || _finishPlayback != finish) {
        return;
      }
      await voice.voice.setVolume(voice.volume * step / _fadeSteps);
    }
    await voice.voice.stop();
    voice
      ..sounding = false
      ..armed = true;
    _clearCompletion();
    finish();
  }

  /// Blendet die bisherige Stimme kurz aus, nachdem die nächste eingesetzt hat.
  void _handOver(_Voice voice) {
    voice.fading = _fade(voice).whenComplete(() => voice.fading = null);
  }

  Future<void> _fade(_Voice voice) async {
    try {
      for (var step = _handoverSteps - 1; step >= 0; step--) {
        await Future<void>.delayed(_handoverDuration ~/ _handoverSteps);
        if (_disposed) return;
        await voice.voice.setVolume(voice.volume * step / _handoverSteps);
      }
      await voice.voice.stop();
      voice.armed = true;
    } catch (_) {
      // Das Ausblenden ist nur Feinschliff; die nächste Stimme klingt weiter.
    } finally {
      voice.sounding = false;
    }
  }

  /// Hält die Stimme sofort an, falls sie noch klingt oder ausblendet.
  Future<void> _silence(_Voice voice) async {
    await voice.fading;
    if (!voice.sounding) return;
    _cancelCompletion(voice);
    try {
      await voice.voice.stop();
      voice.armed = true;
    } finally {
      voice.sounding = false;
    }
  }

  /// Spult eine ausgeklungene Stimme zurück, damit sie wieder bereit ist.
  Future<void> _rewind(_Voice voice) async {
    if (_disposed || voice.sounding) return;
    await voice.voice.stop();
    voice.armed = true;
  }

  Future<void> _load(double frequency) async {
    if (_voices.every((voice) => voice.loadedFrequency == frequency)) return;

    final wave = await _waveFor(frequency);
    if (_disposed) return;
    for (final voice in _voices) {
      if (voice.loadedFrequency == frequency) continue;
      voice.loadedFrequency = null;
      await _silence(voice);
      await voice.voice.load(_bytesFor(voice, wave));
      voice.loadedFrequency = frequency;
      voice.armed = true;
    }
  }

  /// Gibt jeder Stimme eigene Bytes: Auf iOS legt audioplayers die Daten in
  /// einer Datei ab, deren Name vom Inhalt abhängt. Gleiche Bytes würden
  /// beide Stimmen auf dieselbe Datei zeigen lassen, und das Laden der einen
  /// überschriebe die der anderen.
  Uint8List _bytesFor(_Voice voice, Uint8List wave) {
    if (identical(voice, _voices.first)) return wave;
    final copy = Uint8List.fromList(wave);
    // Das letzte Sample liegt in der Stille am Ende; ein Bit ist unhörbar.
    copy[copy.length - 1] ^= 1;
    return copy;
  }

  Future<Uint8List> _waveFor(double frequency) async {
    final cached = _wave;
    if (cached != null && _waveFrequency == frequency) return cached;
    final wave = await _renderWave(frequency);
    _wave = wave;
    _waveFrequency = frequency;
    return wave;
  }

  void _clearCompletion() {
    _fallback?.cancel();
    _fallback = null;
    _finishPlayback = null;
    _voices.forEach(_cancelCompletion);
  }

  /// Beendet das Warten auf das Ende der Wiedergabe. Das wirkt sofort; auf das
  /// Ergebnis des Abbestellens muss niemand warten.
  void _cancelCompletion(_Voice voice) {
    voice.completion?.cancel().ignore();
    voice.completion = null;
  }

  Future<T> _serialized<T>(Future<T> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> dispose() async {
    _disposed = true;
    // Fehler laufender Vorgänge melden deren Aufrufer.
    await _pending;
    _clearCompletion();
    for (final voice in _voices) {
      await voice.fading;
      await voice.voice.dispose();
    }
  }

  static Future<Uint8List> _renderInBackground(double frequency) =>
      compute(renderTuningForkWave, frequency);
}

class _Voice {
  _Voice(this.voice);

  final TuningToneVoice voice;
  StreamSubscription<void>? completion;
  Future<void>? fading;
  double? loadedFrequency;

  /// Die Stimme steht still am Anfang des Tons.
  bool armed = false;

  /// Die Stimme klingt oder blendet gerade aus.
  bool sounding = false;
  double volume = 1;
}

/// Abtastrate des Klangs in Hz.
const tuningForkWaveSampleRate = 32000;

/// Aussteuerung des lautesten Abtastwerts. Der Klang nutzt den Wertebereich
/// fast vollständig, damit der kräftigste Anschlag die volle Lautstärke
/// erreicht.
const tuningForkWavePeak = 0.985;

/// Pegel der Grundschwingung direkt nach dem Anschlag. Darüber liegt nur das
/// kurze Klirren, das ein weicher Begrenzer abfängt.
const _bodyLevel = 0.95;

/// Ab hier begrenzt der Begrenzer weich. Die Grundschwingung bleibt darunter
/// und damit ein reiner Sinus.
const _limiterKnee = 0.95;

/// Hörbare Verdichtung der Hüllkurve: Die Gabel klingt länger und kräftiger
/// nach, ohne ihren reinen Klang zu verlieren.
const _envelopeCompression = 0.45;

/// Verhältnis der ersten beiden Biegeschwingungen einer Stimmgabel zur
/// Grundfrequenz. Sie klingen nicht harmonisch, sondern metallisch.
const _firstClangRatio = 6.267;
const _secondClangRatio = 17.55;

/// Rendert den Klang einer angeschlagenen Stimmgabel als WAV (16 Bit, mono).
///
/// Wie bei einer echten Gabel ist der Nachklang ein nahezu reiner Sinus. Beim
/// Anschlag klirren kurz die unharmonischen Biegeschwingungen der Zinken, und
/// ein weicher, dumpfer Aufprall ist zu hören. Eine leise Oktave gibt dem
/// Anschlag etwas Körper. Das Abklingen folgt [tuningForkDecaySeconds] und ist
/// für kleine Lautsprecher etwas verdichtet.
Uint8List renderTuningForkWave(double frequency) {
  const sampleRate = tuningForkWaveSampleRate;
  // Teiltöne knapp unter der Nyquistfrequenz klingen verzerrt.
  const highestPartial = 0.9 * sampleRate / 2;
  final sampleCount =
      sampleRate * TuningReferenceTonePlayer.waveDuration.inSeconds;
  final dataSize = sampleCount * 2;
  final wave = ByteData(44 + dataSize)
    ..setUint32(0, 0x52494646) // RIFF
    ..setUint32(4, 36 + dataSize, Endian.little)
    ..setUint32(8, 0x57415645) // WAVE
    ..setUint32(12, 0x666D7420) // fmt
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(36, 0x64617461) // data
    ..setUint32(40, dataSize, Endian.little);

  double decayPerSample(double seconds) =>
      math.exp(-1 / (sampleRate * seconds));

  final cyclesPerSample = 2 * math.pi * frequency / sampleRate;
  final decaySeconds = tuningForkDecaySeconds(frequency);
  final bodyDecay = decayPerSample(decaySeconds);
  final octaveDecay = decayPerSample(decaySeconds / 3);
  // Tiefe Gabeln klirren länger nach als hohe.
  final clangSeconds =
      0.16 * math.pow(440 / frequency, 0.3).clamp(0.5, 2.0).toDouble();
  final firstClangDecay = decayPerSample(clangSeconds);
  final secondClangDecay = decayPerSample(0.05);
  final thudDecay = decayPerSample(0.006);
  // Der Aufprall klingt dumpf: Rauschen, nur unterhalb von etwa 700 Hz.
  final thudSmoothing = 1 - math.exp(-2 * math.pi * 700 / sampleRate);

  var body = 1.0;
  var octave = frequency * 2 < highestPartial ? 0.06 : 0.0;
  var firstClang = frequency * _firstClangRatio < highestPartial ? 0.30 : 0.0;
  var secondClang = frequency * _secondClangRatio < highestPartial ? 0.10 : 0.0;
  var thud = 1.05;
  var thudNoise = 0.0;
  var noise = 12345;

  // Gegen Ende blendet der Klang weich aus, wie eine sanft gedämpfte Gabel.
  final fadeSamples = sampleRate * 0.6;
  const fullScale = 32767 * tuningForkWavePeak;
  for (var i = 0; i < sampleCount; i++) {
    final phase = i * cyclesPerSample;
    final attack = math.min(1.0, i / (sampleRate * 0.0015));
    final envelope = math.pow(body, _envelopeCompression).toDouble();
    var tone = envelope * math.sin(phase);
    if (octave > 0) tone += octave * math.sin(2 * phase + 0.3);
    if (firstClang > 0) tone += firstClang * math.sin(_firstClangRatio * phase);
    if (secondClang > 0) {
      tone += secondClang * math.sin(_secondClangRatio * phase);
    }

    noise = (noise * 1103515245 + 12345) & 0x7fffffff;
    thudNoise += thudSmoothing * ((noise / 0x3fffffff - 1) - thudNoise);
    final sample = _bodyLevel * (attack * tone + thud * thudNoise);

    final tail = math.min(1.0, (sampleCount - 1 - i) / fadeSamples);
    wave.setInt16(
      44 + 2 * i,
      (_softLimit(sample) * tail * fullScale).round(),
      Endian.little,
    );

    body *= bodyDecay;
    octave *= octaveDecay;
    firstClang *= firstClangDecay;
    secondClang *= secondClangDecay;
    thud *= thudDecay;
  }
  return wave.buffer.asUint8List();
}

/// Lässt Werte bis [_limiterKnee] unverändert und rundet darüber weich bis
/// zur vollen Aussteuerung ab.
double _softLimit(double sample) {
  final magnitude = sample.abs();
  if (magnitude <= _limiterKnee) return sample;
  const headroom = 1 - _limiterKnee;
  final limited =
      _limiterKnee + headroom * _tanh((magnitude - _limiterKnee) / headroom);
  return sample < 0 ? -limited : limited;
}

double _tanh(double x) {
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}
