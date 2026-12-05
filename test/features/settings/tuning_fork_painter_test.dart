import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _side = 240.0;
const _pixels = 240 * 240;

TuningForkResonance _struck(double level, {int atMs = 0}) =>
    TuningForkResonance()..strike(
      frequency: 440,
      level: level,
      at: Duration(milliseconds: atMs),
    );

/// Zeichnet die Gabel zum Zeitpunkt [time] und liefert die Pixel (RGBA).
Future<Uint8List> _render(
  WidgetTester tester,
  TuningForkResonance resonance,
  Duration time, {
  Brightness brightness = Brightness.light,
}) async {
  final key = GlobalKey();
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF3B6FD8),
    brightness: brightness,
  );
  tester.view
    ..physicalSize = const Size(_side, _side)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(colorScheme: scheme),
      home: Material(
        color: scheme.surface,
        child: RepaintBoundary(
          key: key,
          child: SizedBox.square(
            dimension: _side,
            child: TuningForkModel(
              resonance: resonance,
              time: ValueNotifier(time),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  final bytes = await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

int _channelChange(Uint8List a, Uint8List b, int index) => math.max(
  math.max((a[index] - b[index]).abs(), (a[index + 1] - b[index + 1]).abs()),
  (a[index + 2] - b[index + 2]).abs(),
);

/// Anzahl der Pixel, die sich zwischen zwei Bildern merklich unterscheiden.
int _changedPixels(Uint8List a, Uint8List b) {
  expect(a.length, b.length);
  var changed = 0;
  for (var index = 0; index < a.length; index += 4) {
    if (_channelChange(a, b, index) > 6) changed++;
  }
  return changed;
}

/// Anzahl der Pixel, die vom Hintergrund in der Bildecke abweichen.
int _paintedPixels(Uint8List pixels) {
  final background = Uint8List.fromList(pixels.sublist(0, 4));
  var painted = 0;
  for (var index = 0; index < pixels.length; index += 4) {
    final change = math.max(
      math.max(
        (pixels[index] - background[0]).abs(),
        (pixels[index + 1] - background[1]).abs(),
      ),
      (pixels[index + 2] - background[2]).abs(),
    );
    if (change > 6) painted++;
  }
  return painted;
}

void main() {
  group('Zeichnung der Gabel', () {
    testWidgets('eine ruhende Gabel ist zu sehen und steht still', (
      tester,
    ) async {
      final resonance = TuningForkResonance();

      final early = await _render(tester, resonance, Duration.zero);
      final late = await _render(tester, resonance, const Duration(seconds: 5));

      expect(_changedPixels(early, late), 0);
      // Die Gabel füllt einen spürbaren Teil des Bildes, aber nicht alles.
      expect(
        _paintedPixels(early),
        inInclusiveRange(_pixels * 0.03, _pixels / 3),
      );
    });

    testWidgets('zeichnet auch im dunklen Design', (tester) async {
      final pixels = await _render(
        tester,
        TuningForkResonance(),
        Duration.zero,
        brightness: Brightness.dark,
      );

      expect(
        _paintedPixels(pixels),
        inInclusiveRange(_pixels * 0.03, _pixels / 3),
      );
    });

    testWidgets('eine angeschlagene Gabel sieht anders aus als eine ruhende', (
      tester,
    ) async {
      final rest = await _render(tester, TuningForkResonance(), Duration.zero);
      final ringing = await _render(
        tester,
        _struck(1),
        const Duration(milliseconds: 150),
      );

      expect(_changedPixels(rest, ringing), greaterThan(_pixels * 0.02));
    });

    testWidgets('je stärker der Anschlag, desto mehr ändert sich am Bild', (
      tester,
    ) async {
      final rest = await _render(tester, TuningForkResonance(), Duration.zero);

      for (final ms in [40, 150]) {
        final time = Duration(milliseconds: ms);
        final soft = await _render(tester, _struck(0.3), time);
        final medium = await _render(tester, _struck(0.6), time);
        final hard = await _render(tester, _struck(1), time);

        final softChange = _changedPixels(rest, soft);
        final mediumChange = _changedPixels(rest, medium);
        final hardChange = _changedPixels(rest, hard);
        expect(softChange, greaterThan(0), reason: 'bei $ms ms');
        expect(mediumChange, greaterThan(softChange), reason: 'bei $ms ms');
        expect(hardChange, greaterThan(mediumChange), reason: 'bei $ms ms');
      }
    });

    testWidgets('der zweite Anschlag blitzt erneut auf', (tester) async {
      final once = _struck(0.8);
      final twice = _struck(0.8)
        ..strike(
          frequency: 440,
          level: 0.8,
          at: const Duration(milliseconds: 200),
        );
      const shortlyAfterSecond = Duration(milliseconds: 215);

      final oneStrike = await _render(tester, once, shortlyAfterSecond);
      final twoStrikes = await _render(tester, twice, shortlyAfterSecond);

      expect(_changedPixels(oneStrike, twoStrikes), greaterThan(500));
    });

    testWidgets('nach dem Ausklingen sieht die Gabel wieder aus wie in Ruhe', (
      tester,
    ) async {
      final rest = await _render(tester, TuningForkResonance(), Duration.zero);
      final after = await _render(
        tester,
        _struck(1),
        const Duration(seconds: 15),
      );

      expect(_changedPixels(rest, after), 0);
    });

    testWidgets('zeichnet zu jeder Zeit ohne Fehler', (tester) async {
      final resonance = _struck(1)
        ..strike(
          frequency: 440,
          level: 0.7,
          at: const Duration(milliseconds: 180),
        );

      for (final ms in [
        -500,
        0,
        1,
        8,
        23,
        68,
        91,
        180,
        250,
        1000,
        5000,
        20000,
      ]) {
        await _render(tester, resonance, Duration(milliseconds: ms));

        expect(tester.takeException(), isNull, reason: 'bei $ms ms');
      }
    });
  });

  group('Neuzeichnen', () {
    final sharedResonance = TuningForkResonance();
    final sharedTime = ValueNotifier(Duration.zero);

    TuningForkPainter painter({
      TuningForkResonance? resonance,
      ValueNotifier<Duration>? time,
      Color accent = Colors.blue,
      bool isDark = false,
    }) => TuningForkPainter(
      resonance: resonance ?? sharedResonance,
      time: time ?? sharedTime,
      accent: accent,
      isDark: isDark,
    );

    test('nur wenn sich etwas an der Darstellung ändert', () {
      final base = painter();

      expect(base.shouldRepaint(painter()), isFalse);
      expect(base.shouldRepaint(painter(accent: Colors.red)), isTrue);
      expect(base.shouldRepaint(painter(isDark: true)), isTrue);
      expect(
        base.shouldRepaint(painter(resonance: TuningForkResonance())),
        isTrue,
      );
      expect(
        base.shouldRepaint(painter(time: ValueNotifier(Duration.zero))),
        isTrue,
      );
    });
  });
}
