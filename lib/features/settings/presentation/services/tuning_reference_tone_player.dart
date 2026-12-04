import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:flutter/foundation.dart';

class TuningReferenceTonePlayer {
  TuningReferenceTonePlayer({AudioPlayer? player})
    : _player = player ?? AudioPlayer();

  static const _duration = Duration(seconds: 5);
  static const _fadeDuration = Duration(milliseconds: 120);
  static const _fadeSteps = 6;

  final AudioPlayer _player;
  StreamSubscription<void>? _completion;
  Timer? _fallback;
  VoidCallback? _finishPlayback;
  Future<void>? _starting;
  Future<void> _pending = Future.value();
  double? _loadedFrequency;
  double _volume = 1;
  bool _disposed = false;

  /// Lädt den Ton für [frequency] vor, damit der nächste Anschlag ohne
  /// Verzögerung klingt. Ein klingender Ton wird dabei nicht unterbrochen.
  ///
  /// Schlägt das Vorladen fehl, lädt der nächste Anschlag selbst und meldet
  /// den Fehler dort.
  Future<void> prepare(double frequency) {
    if (_disposed) return Future.value();
    return _serialized(() async {
      if (_disposed || _player.state == PlayerState.playing) return;
      await _load(frequency);
    }).catchError((Object _) {});
  }

  /// Spielt den Ton für [frequency] mit der Lautstärke [volume] (0 bis 1).
  Future<void> play(
    double frequency, {
    double volume = 1,
    required VoidCallback onComplete,
  }) {
    if (_disposed) return Future.value();

    return _starting ??= _serialized(
      () => _play(frequency, volume, onComplete),
    ).whenComplete(() => _starting = null);
  }

  /// Lässt einen klingenden Ton rasch ausklingen und meldet ihn als beendet.
  Future<void> fadeOut() {
    if (_disposed) return Future.value();
    return _serialized(_fadeOut);
  }

  Future<void> _play(
    double frequency,
    double volume,
    VoidCallback onComplete,
  ) async {
    await _clearCompletion();
    await _player.stop();
    await _load(frequency);
    if (_disposed) return;

    var completed = false;
    void finish() {
      if (completed || _disposed) return;
      completed = true;
      _fallback?.cancel();
      _finishPlayback = null;
      onComplete();
    }

    _finishPlayback = finish;
    _completion = _player.onPlayerComplete.listen((_) => finish());
    try {
      _volume = volume.clamp(0.0, 1.0);
      await _player.setVolume(_volume);
      await _player.resume();
      if (!completed && !_disposed) {
        _fallback = Timer(
          _duration + const Duration(milliseconds: 250),
          finish,
        );
      }
    } catch (_) {
      await _clearCompletion();
      rethrow;
    }
  }

  Future<void> _fadeOut() async {
    final finish = _finishPlayback;
    if (finish == null || _player.state != PlayerState.playing) return;

    for (var step = _fadeSteps - 1; step >= 0; step--) {
      await Future<void>.delayed(_fadeDuration ~/ _fadeSteps);
      if (_disposed || _finishPlayback != finish) return;
      await _player.setVolume(_volume * step / _fadeSteps);
    }
    await _player.stop();
    await _clearCompletion();
    finish();
  }

  Future<void> _load(double frequency) async {
    if (_loadedFrequency == frequency) return;

    _loadedFrequency = null;
    final wave = await compute(_renderForkWave, frequency);
    if (_disposed) return;

    await _player.setAudioContext(
      AudioContextConfig(
        route: AudioContextConfigRoute.speaker,
        respectSilence: false,
      ).build(),
    );
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setSource(BytesSource(wave, mimeType: 'audio/wav'));
    _loadedFrequency = frequency;
  }

  Future<void> _clearCompletion() async {
    _fallback?.cancel();
    _fallback = null;
    _finishPlayback = null;
    await _completion?.cancel();
    _completion = null;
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
    await _clearCompletion();
    await _player.dispose();
  }
}

Uint8List _renderForkWave(double frequency) {
  const sampleRate = 32000;
  final sampleCount =
      sampleRate * TuningReferenceTonePlayer._duration.inSeconds;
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

  final cyclesPerSample = 2 * math.pi * frequency / sampleRate;
  final bodyDecay = math.exp(
    -1 / (sampleRate * tuningForkDecaySeconds(frequency)),
  );
  final strikeDecay = math.exp(-1 / (sampleRate * 0.035));
  final strikeMode = frequency * 6.25 < sampleRate / 2 ? 0.075 : 0.0;
  var body = 1.0;
  var strike = strikeMode;

  for (var i = 0; i < sampleCount; i++) {
    final phase = i * cyclesPerSample;
    final attack = math.min(1, i / (sampleRate * 0.002));
    final tail = math.min(1, (sampleCount - 1 - i) / (sampleRate * 0.18));
    final sample =
        attack *
        tail *
        (0.62 * body * math.sin(phase) + strike * math.sin(6.25 * phase));
    wave.setInt16(44 + 2 * i, (sample * 32767).round(), Endian.little);
    body *= bodyDecay;
    strike *= strikeDecay;
  }
  return wave.buffer.asUint8List();
}
