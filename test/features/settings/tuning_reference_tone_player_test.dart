import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/features/settings/presentation/services/tuning_reference_tone_player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wiedergabespur, die ihre Aufrufe mitschreibt.
class _FakeVoice implements TuningToneVoice {
  _FakeVoice(this.name, this.log);

  final String name;
  final List<String> log;
  final completion = StreamController<void>.broadcast();
  final volumes = <double>[];
  final loaded = <Uint8List>[];
  int loads = 0;
  int starts = 0;
  int stops = 0;
  bool disposed = false;
  Object? startError;

  @override
  Future<void> load(Uint8List wave) async {
    loads++;
    loaded.add(wave);
    log.add('$name:load');
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
    log.add('$name:volume');
  }

  @override
  Future<void> start() async {
    final error = startError;
    if (error != null) throw error;
    starts++;
    log.add('$name:start');
  }

  @override
  Future<void> stop() async {
    stops++;
    log.add('$name:stop');
  }

  @override
  Stream<void> get onComplete => completion.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await completion.close();
  }
}

class _Rig {
  _Rig({Future<void>? renderGate}) {
    player = TuningReferenceTonePlayer(
      createVoice: () => voices[_created++],
      renderWave: (frequency) async {
        renders.add(frequency);
        await renderGate;
        return Uint8List(4);
      },
    );
  }

  final log = <String>[];
  late final voices = [_FakeVoice('A', log), _FakeVoice('B', log)];
  final renders = <double>[];
  late final TuningReferenceTonePlayer player;
  var _created = 0;
  final completions = <int>[];

  VoidCallback complete(int id) =>
      () => completions.add(id);

  Future<void> play(int id, {double volume = 1, double frequency = 440}) =>
      player.play(frequency, volume: volume, onComplete: complete(id));
}

/// Lässt Ausblenden und aufgeschobene Vorgänge ablaufen.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 80));

void main() {
  group('renderTuningForkWave', () {
    List<int> samplesOf(Uint8List wave) {
      final data = ByteData.sublistView(wave);
      return [
        for (var offset = 44; offset < wave.length; offset += 2)
          data.getInt16(offset, Endian.little),
      ];
    }

    double rms(List<int> samples, double fromSeconds, double toSeconds) {
      final from = (fromSeconds * tuningForkWaveSampleRate).round();
      final to = (toSeconds * tuningForkWaveSampleRate).round();
      var sum = 0.0;
      for (var i = from; i < to; i++) {
        sum += samples[i] * samples[i].toDouble();
      }
      return math.sqrt(sum / (to - from)) / 32768;
    }

    test('schreibt eine gültige WAV-Datei', () {
      final wave = renderTuningForkWave(440);
      final data = ByteData.sublistView(wave);

      expect(String.fromCharCodes(wave.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wave.sublist(8, 12)), 'WAVE');
      expect(data.getUint32(24, Endian.little), tuningForkWaveSampleRate);
      expect(data.getUint16(34, Endian.little), 16);
      expect(
        data.getUint32(40, Endian.little),
        tuningForkWaveSampleRate * 5 * 2,
      );
      expect(wave.length, 44 + tuningForkWaveSampleRate * 5 * 2);
    });

    test('nutzt den Wertebereich fast voll aus, ohne zu übersteuern', () {
      for (final frequency in [65.4, 440.0, 1046.5, 1975.5]) {
        final samples = samplesOf(renderTuningForkWave(frequency));
        final peak = samples.map((sample) => sample.abs()).reduce(math.max);

        // Der lauteste Anschlag erreicht die volle Aussteuerung.
        expect(peak, greaterThan(32767 * 0.97), reason: '$frequency Hz');
        expect(peak, lessThanOrEqualTo(32767), reason: '$frequency Hz');
      }
    });

    test('klingt deutlich lauter als eine reine, halb ausgesteuerte Welle', () {
      final samples = samplesOf(renderTuningForkWave(440));

      // Ein Sinus mit Spitzenwert 0,7 hat einen Effektivwert von knapp 0,5.
      expect(rms(samples, 0.05, 0.6), greaterThan(0.55));
    });

    /// Amplitude des Teiltons bei [frequency] im Zeitfenster, relativ zur
    /// vollen Aussteuerung.
    double partial(
      List<int> samples,
      double frequency,
      double fromSeconds,
      double toSeconds,
    ) {
      final from = (fromSeconds * tuningForkWaveSampleRate).round();
      final to = (toSeconds * tuningForkWaveSampleRate).round();
      var re = 0.0;
      var im = 0.0;
      for (var i = from; i < to; i++) {
        final phase = 2 * math.pi * frequency * i / tuningForkWaveSampleRate;
        re += samples[i] * math.cos(phase);
        im += samples[i] * math.sin(phase);
      }
      return 2 * math.sqrt(re * re + im * im) / (to - from) / 32768;
    }

    test('klingt nach dem Anschlag wie eine Gabel nahezu rein', () {
      final samples = samplesOf(renderTuningForkWave(440));
      final fundamental = partial(samples, 440, 0.5, 1.0);

      // Weder Summen noch Schnarren: Obertöne bleiben weit unter 1 %.
      expect(partial(samples, 1320, 0.5, 1.0), lessThan(fundamental * 0.01));
      expect(partial(samples, 880, 0.5, 1.0), lessThan(fundamental * 0.02));
    });

    test('klirrt beim Anschlag metallisch und klingt dann rein', () {
      final samples = samplesOf(renderTuningForkWave(440));
      const clang = 440 * 6.267;

      expect(partial(samples, clang, 0, 0.05), greaterThan(0.1));
      expect(partial(samples, clang, 1.0, 1.2), lessThan(0.005));
    });

    test('hat die gewünschte Tonhöhe', () {
      for (final frequency in [110.0, 440.0, 880.0]) {
        final samples = samplesOf(renderTuningForkWave(frequency));
        // Nulldurchgänge nach dem Klirren des Anschlags.
        const from = 0.3 * tuningForkWaveSampleRate;
        const to = 0.5 * tuningForkWaveSampleRate;
        var crossings = 0;
        for (var i = from.round(); i < to.round(); i++) {
          if (samples[i] <= 0 && samples[i + 1] > 0) crossings++;
        }
        final measured = crossings / 0.2;

        expect(measured, closeTo(frequency, frequency * 0.04 + 6));
      }
    });

    test('klingt ab und endet leise', () {
      final samples = samplesOf(renderTuningForkWave(440));

      expect(rms(samples, 1.0, 1.2), lessThan(rms(samples, 0, 0.2) * 0.75));
      expect(rms(samples, 3, 3.2), lessThan(rms(samples, 1, 1.2)));
      expect(samples.last.abs(), lessThan(40));
    });

    test('liefert auch für sehr hohe Töne einen sauberen Klang', () {
      final samples = samplesOf(renderTuningForkWave(1975.5));

      expect(samples.any((sample) => sample != 0), isTrue);
      expect(rms(samples, 0, 0.5), greaterThan(0.3));
    });
  });

  group('TuningReferenceTonePlayer', () {
    test('lädt den Ton einmal und in jede Stimme', () async {
      final rig = _Rig();

      await rig.player.prepare(440);
      await rig.player.prepare(440);

      expect(rig.renders, [440]);
      expect(rig.voices.map((voice) => voice.loads), [1, 1]);

      await rig.player.prepare(523.25);
      expect(rig.renders, [440, 523.25]);
      expect(rig.voices.map((voice) => voice.loads), [2, 2]);
      await rig.player.dispose();
    });

    test(
      'gibt jeder Stimme eigene Bytes, damit keine Datei geteilt wird',
      () async {
        final rig = _Rig();
        await rig.play(1);

        final first = rig.voices[0].loaded.single;
        final second = rig.voices[1].loaded.single;
        expect(first, isNot(orderedEquals(second)));
        expect(first.length, second.length);
      },
    );

    test('spielt den ersten Anschlag mit der gewünschten Lautstärke', () async {
      final rig = _Rig();

      await rig.play(1, volume: 0.6);

      expect(rig.voices[0].volumes, [0.6]);
      expect(rig.voices[0].starts, 1);
      expect(rig.voices[1].starts, 0);
      // Die Lautstärke steht, bevor der Ton einsetzt.
      expect(rig.log.indexOf('A:volume'), lessThan(rig.log.indexOf('A:start')));
      await rig.player.dispose();
    });

    test('begrenzt die Lautstärke auf 0 bis 1', () async {
      final rig = _Rig();

      await rig.play(1, volume: 3);
      await rig.play(2, volume: -1);

      expect(rig.voices[0].volumes.first, 1);
      expect(rig.voices[1].volumes.first, 0);
      await rig.player.dispose();
    });

    test('Stopp verwirft Anschläge, deren Ton noch lädt', () async {
      final renderGate = Completer<void>();
      final rig = _Rig(renderGate: renderGate.future);
      final first = rig.play(1);
      final queued = rig.play(2);
      await Future<void>.delayed(Duration.zero);
      expect(rig.renders, [440]);

      final stop = rig.player.stop();
      renderGate.complete();
      await Future.wait([first, queued, stop]);
      expect(rig.voices.map((voice) => voice.starts), [0, 0]);
      expect(rig.completions, isEmpty);

      await rig.play(3, volume: 0.5);
      expect(rig.voices[0].starts, 1);
      await rig.player.stop();
      expect(rig.voices[0].stops, 1);
      expect(rig.completions, isEmpty);
      await rig.player.dispose();
    });

    test('ein zweiter Anschlag setzt ein, bevor der erste verstummt', () async {
      final rig = _Rig();
      await rig.play(1, volume: 0.7);

      await rig.play(2, volume: 1);
      await _settle();

      expect(rig.voices[1].starts, 1);
      expect(rig.voices[1].volumes.first, 1);
      // Erst startet die zweite Stimme, dann blendet die erste aus.
      expect(
        rig.log.indexOf('B:start'),
        lessThan(rig.log.lastIndexOf('A:stop')),
      );
      final fade = rig.voices[0].volumes.skip(1).toList();
      expect(fade, isNotEmpty);
      expect(fade.last, 0);
      expect(fade, orderedEquals([...fade]..sort((a, b) => b.compareTo(a))));
      expect(rig.voices[0].stops, 1);
      await rig.player.dispose();
    });

    test('nur der letzte Anschlag meldet sein Ende', () async {
      final rig = _Rig();
      await rig.play(1);
      await rig.play(2);
      await _settle();

      rig.voices[0].completion.add(null);
      await pumpEventQueue();
      expect(rig.completions, isEmpty);

      rig.voices[1].completion.add(null);
      await pumpEventQueue();
      expect(rig.completions, [2]);
      await rig.player.dispose();
    });

    test('die Stimmen wechseln sich bei jedem Anschlag ab', () async {
      final rig = _Rig();

      for (var i = 0; i < 5; i++) {
        await rig.play(i);
        await _settle();
      }

      expect(rig.voices[0].starts, 3);
      expect(rig.voices[1].starts, 2);
      await rig.player.dispose();
    });

    test('schnelle Anschläge hintereinander klingen alle', () async {
      final rig = _Rig();

      final plays = [
        rig.play(1, volume: 0.5),
        rig.play(2, volume: 0.7),
        rig.play(3, volume: 0.9),
      ];
      await Future.wait(plays);
      await _settle();

      expect(rig.voices[0].starts + rig.voices[1].starts, 3);
      expect([
        ...rig.voices[0].volumes,
        ...rig.voices[1].volumes,
      ], containsAll([0.5, 0.7, 0.9]));
      await rig.player.dispose();
    });

    test('eine ausgeklungene Stimme wird zurückgespult', () async {
      final rig = _Rig();
      await rig.play(1);

      rig.voices[0].completion.add(null);
      await _settle();

      expect(rig.completions, [1]);
      expect(rig.voices[0].stops, 1);

      // Beim nächsten Anschlag ist die andere Stimme dran, danach wieder die
      // erste, die am Anfang bereitsteht.
      await rig.play(2);
      await rig.play(3);
      await _settle();
      expect(rig.voices[0].starts, 2);
      await rig.player.dispose();
    });

    test('ein anderer Ton ersetzt den klingenden', () async {
      final rig = _Rig();
      await rig.play(1, frequency: 440);

      await rig.play(2, frequency: 523.25);

      expect(rig.renders, [440, 523.25]);
      expect(rig.voices.map((voice) => voice.loads), [2, 2]);
      expect(rig.voices[0].stops, greaterThanOrEqualTo(1));
      expect(rig.voices[1].starts, 1);
      await rig.player.dispose();
    });

    test('fadeOut blendet aus und meldet das Ende', () async {
      final rig = _Rig();
      await rig.play(1, volume: 0.8);

      await rig.player.fadeOut();

      expect(rig.completions, [1]);
      expect(rig.voices[0].volumes.last, 0);
      expect(rig.voices[0].stops, 1);
      await rig.player.dispose();
    });

    test('fadeOut ohne klingenden Ton tut nichts', () async {
      final rig = _Rig();

      await rig.player.fadeOut();

      expect(rig.completions, isEmpty);
      expect(rig.log, isEmpty);
      await rig.player.dispose();
    });

    test('ein neuer Anschlag unterbricht das Ausblenden sofort', () async {
      final rig = _Rig();
      await rig.play(1);

      final fade = rig.player.fadeOut();
      final strike = rig.play(2);
      await Future.wait([fade, strike]);
      await _settle();

      // Der erste Klang wird nicht als beendet gemeldet, der zweite klingt.
      expect(rig.completions, isEmpty);
      expect(rig.voices[1].starts, 1);
      expect(
        rig.voices[0].volumes.where((volume) => volume == 0),
        hasLength(1),
      );
      await rig.player.dispose();
    });

    test(
      'ein Fehler beim Starten wird gemeldet und blockiert nichts',
      () async {
        final rig = _Rig();
        rig.voices[0].startError = StateError('kein Ton');

        await expectLater(rig.play(1), throwsStateError);
        rig.voices[0].startError = null;
        await rig.play(2);

        expect(rig.completions, isEmpty);
        // Der Fehlschlag hat keine Stimme belegt: Die erste startet jetzt.
        expect(rig.voices[0].starts, 1);
        await rig.player.dispose();
      },
    );

    test('dispose gibt alle Stimmen frei', () async {
      final rig = _Rig();
      await rig.play(1);

      await rig.player.dispose();

      expect(rig.voices.every((voice) => voice.disposed), isTrue);
      final starts = rig.voices[0].starts + rig.voices[1].starts;
      await rig.play(2);
      expect(rig.voices[0].starts + rig.voices[1].starts, starts);
    });
  });

  // testWidgets simuliert die Zeit für den Ersatz-Timer.
  testWidgets('meldet das Ende auch ohne Rückmeldung der Wiedergabe', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.play(1);

    await tester.pump(const Duration(seconds: 5));
    expect(rig.completions, isEmpty);
    await tester.pump(const Duration(milliseconds: 300));

    expect(rig.completions, [1]);
    await rig.player.dispose();
  });
}
