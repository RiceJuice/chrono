import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

const _sampleRate = 44100;
const _blockSize = 2048;

/// PCM16-Rohdaten (mono, little endian) eines Tons mit leichten Obertönen,
/// wie sie eine Stimme hat.
Uint8List _tone(double frequency, {int blocks = 12, double amplitude = 0.4}) {
  final samples = blocks * _blockSize;
  final data = ByteData(samples * 2);
  for (var i = 0; i < samples; i++) {
    final phase = 2 * math.pi * frequency * i / _sampleRate;
    final value =
        amplitude *
        (0.8 * math.sin(phase) +
            0.15 * math.sin(2 * phase) +
            0.05 * math.sin(3 * phase));
    data.setInt16(i * 2, (value * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

Uint8List _silence({int blocks = 1}) => Uint8List(blocks * _blockSize * 2);

/// Teilt [bytes] in Stücke wechselnder Größe, wie sie vom Mikrofon kommen.
Stream<Uint8List> _chunked(Uint8List bytes, {List<int> sizes = const [4096]}) {
  final chunks = <Uint8List>[];
  var offset = 0;
  var index = 0;
  while (offset < bytes.length) {
    final size = math.min(sizes[index++ % sizes.length], bytes.length - offset);
    chunks.add(Uint8List.sublistView(bytes, offset, offset + size));
    offset += size;
  }
  return Stream.fromIterable(chunks);
}

Future<List<double?>> _track(
  Uint8List bytes, {
  TuningPitchTracker? tracker,
  List<int> sizes = const [4096],
}) => (tracker ?? TuningPitchTracker())
    .track(_chunked(bytes, sizes: sizes))
    .toList();

Uint8List _concat(List<Uint8List> parts) {
  final builder = BytesBuilder();
  for (final part in parts) {
    builder.add(part);
  }
  return builder.takeBytes();
}

void main() {
  group('TuningPitchTracker', () {
    test('erkennt gesungene Töne über den ganzen Stimmumfang', () async {
      for (final frequency in [98.0, 220.0, 440.0, 659.26, 1046.5]) {
        final results = await _track(_tone(frequency));

        expect(results, isNotEmpty, reason: '$frequency Hz');
        expect(
          results.last,
          closeTo(frequency, frequency * 0.005),
          reason: '$frequency Hz',
        );
      }
    });

    test('setzt beliebig zerteilte Rohdaten richtig zusammen', () async {
      final results = await _track(_tone(440), sizes: const [1000, 37, 5000]);

      expect(results, hasLength(12));
      expect(results.last, closeTo(440, 2));
    });

    test('meldet bei zu leisen Tönen und Stille nichts', () async {
      expect(await _track(_tone(440, amplitude: 0.003)), isEmpty);
      expect(await _track(_silence(blocks: 20)), isEmpty);
    });

    test('ignoriert Frequenzen außerhalb des Stimmbereichs', () async {
      expect(await _track(_tone(45, blocks: 8)), isEmpty);
    });

    test('meldet null, sobald die Stimme verstummt', () async {
      final results = await _track(
        _concat([_tone(440, blocks: 6), _silence(blocks: 20)]),
      );

      expect(results.where((value) => value != null), hasLength(6));
      expect(results.last, isNull);
      // Kurze Pausen zwischen zwei Tönen lassen die Anzeige stehen.
      final shortPause = await _track(
        _concat([_tone(440, blocks: 4), _silence(blocks: 5)]),
      );
      expect(shortPause, isNot(contains(null)));
    });

    test('der Median glättet einzelne Ausreißer', () async {
      final results = await _track(
        _concat([
          _tone(440, blocks: 5),
          _tone(880, blocks: 1),
          _tone(440, blocks: 3),
        ]),
      );

      expect(results.every((value) => (value! - 440).abs() < 2), isTrue);
    });

    test('dämpft Vibrato und folgt einer neuen Note', () async {
      final results = await _track(
        _concat([
          for (var i = 0; i < 16; i++) _tone(i.isEven ? 432 : 448, blocks: 1),
          _tone(466.16, blocks: 9),
        ]),
      );

      expect(results.skip(8).take(8), everyElement(closeTo(440, 2)));
      expect(results[20], greaterThan(460));
      expect(results.last, closeTo(466.16, 2));
    });

    test('Abbestellen wirkt sofort, auch während Stille', () async {
      final pcm = StreamController<Uint8List>();
      final subscription = TuningPitchTracker()
          .track(pcm.stream)
          .listen((_) {});
      pcm.add(_silence(blocks: 20));
      await pumpEventQueue();

      await subscription.cancel().timeout(const Duration(seconds: 1));
      expect(pcm.hasListener, isFalse);
      await pcm.close();
    });

    test('reset verwirft alte Messungen', () async {
      final tracker = TuningPitchTracker();
      await _track(_tone(440, blocks: 8), tracker: tracker);
      tracker.reset();

      final results = await _track(_tone(523.25, blocks: 1), tracker: tracker);
      expect(results.single, closeTo(523.25, 2));
    });
  });

  group('pcm16ToSamples', () {
    test('wertet beide Bytes mit Vorzeichen aus', () {
      final bytes = Uint8List.fromList([0x00, 0x80, 0xFF, 0x7F, 0x00, 0x00]);
      expect(pcm16ToSamples(bytes), [-1.0, 32767 / 32768, 0.0]);
    });

    test('berücksichtigt den Versatz einer Teilansicht', () {
      final bytes = Uint8List.fromList([0x01, 0x00, 0x00, 0x40]);
      expect(pcm16ToSamples(Uint8List.sublistView(bytes, 2)), [0.5]);
    });
  });

  test('rootMeanSquare entspricht dem Effektivwert', () {
    expect(rootMeanSquare(const []), 0);
    expect(rootMeanSquare(const [0.5, -0.5, 0.5, -0.5]), 0.5);
  });
}
