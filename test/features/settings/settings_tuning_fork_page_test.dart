import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_fork_strike_detector.dart';
import 'package:chronoapp/features/settings/presentation/pages/settings_tuning_fork_page.dart';
import 'package:chronoapp/features/settings/presentation/providers/tuning_fork_providers.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tuning_test_fakes.dart';

const _gravity = 9.80665;
const _motionKey = 'tuning_fork_motion_strike_enabled';

class _Harness {
  _Harness(this.tester);

  final WidgetTester tester;
  final sensor = StreamController<AccelerationSample>.broadcast();
  final player = FakeTuningTonePlayer();
  final detector = FakeTuningPitchDetector();
  var _sensorTime = Duration.zero;

  Future<void> pump({Map<String, Object> preferences = const {}}) async {
    SharedPreferences.setMockInitialValues(preferences);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tuningForkAccelerationSourceProvider.overrideWithValue(
            () => sensor.stream,
          ),
          tuningReferenceTonePlayerFactoryProvider.overrideWithValue(
            () => player,
          ),
          tuningPitchDetectorFactoryProvider.overrideWithValue(() => detector),
        ],
        child: const MaterialApp(home: SettingsTuningForkPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Ein ruhig gehaltenes Handy, auf Wunsch mit einem kräftigen Klopfer.
  Future<void> holdPhone({bool knock = false, int samples = 40}) async {
    for (var i = 0; i < samples; i++) {
      final knockMs = 10.0 * i - 203;
      final pulse = knock && knockMs >= 0 && knockMs <= 15
          ? 3 * math.sin(math.pi * knockMs / 15)
          : 0.0;
      sensor.add(
        AccelerationSample(
          timestamp: _sensorTime,
          x: pulse * _gravity,
          y: 0,
          z: _gravity,
        ),
      );
      _sensorTime += const Duration(milliseconds: 10);
    }
    await tester.pump();
  }

  Future<void> dispose() => sensor.close();
}

Future<_Harness> _pumpPage(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
}) async {
  final harness = _Harness(tester);
  addTearDown(harness.dispose);
  await harness.pump(preferences: preferences);
  return harness;
}

Finder _chip(String label) => find.widgetWithText(FilterChip, label);

bool _isSelected(WidgetTester tester, String label) =>
    tester.widget<FilterChip>(_chip(label)).selected;

void main() {
  testWidgets('Anschlagen des Handys lässt die Stimmgabel erklingen', (
    tester,
  ) async {
    final page = await _pumpPage(tester);

    expect(find.text('Zum Anschlagen antippen'), findsOneWidget);
    await page.holdPhone();
    await tester.pumpAndSettle();
    expect(find.text('Antippen oder Handy ans Knie klopfen'), findsOneWidget);
    expect(_isSelected(tester, 'Klopfen'), isTrue);
    expect(page.player.plays, isEmpty);

    await page.holdPhone(knock: true);
    await tester.pumpAndSettle();

    expect(page.player.plays, hasLength(1));
    final play = page.player.plays.single;
    expect(play.frequency, closeTo(440, 1e-9));
    expect(play.volume, inExclusiveRange(0.4, 1));
    expect(find.text('Klingt aus'), findsOneWidget);
  });

  testWidgets('ein Klopfer während einer Berührung zählt nicht', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    await page.holdPhone();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Grundton wählen')),
    );
    await page.holdPhone(knock: true);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(page.player.plays, isEmpty);
  });

  testWidgets('ausgeschaltetes Klopfen hört nicht auf den Sensor', (
    tester,
  ) async {
    final page = await _pumpPage(tester, preferences: {_motionKey: false});

    expect(page.sensor.hasListener, isFalse);
    expect(_isSelected(tester, 'Klopfen'), isFalse);
    expect(find.text('Zum Anschlagen antippen'), findsOneWidget);

    await tester.tap(_chip('Klopfen'));
    await tester.pumpAndSettle();

    expect(page.sensor.hasListener, isTrue);
    expect(_isSelected(tester, 'Klopfen'), isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(_motionKey), isTrue);
  });

  testWidgets('ein fehlender Sensor blendet den Schalter fürs Klopfen aus', (
    tester,
  ) async {
    final page = await _pumpPage(tester);

    // Solange unklar ist, ob Messwerte kommen, bleibt der Schalter, der
    // Hinweis aufs Klopfen aber noch aus.
    expect(_chip('Klopfen'), findsOneWidget);
    expect(find.text('Zum Anschlagen antippen'), findsOneWidget);

    page.sensor.addError(StateError('Kein Sensor'));
    await tester.pumpAndSettle();

    expect(_chip('Klopfen'), findsNothing);
    expect(_chip('Singen'), findsOneWidget);
    expect(find.text('Zum Anschlagen antippen'), findsOneWidget);
  });

  testWidgets('im Hintergrund ruht der Sensor', (tester) async {
    final page = await _pumpPage(tester);
    expect(page.sensor.hasListener, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(page.sensor.hasListener, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(page.sensor.hasListener, isTrue);
  });

  testWidgets('beim Singen zeigt die Seite Frequenz, Ton und Abweichung', (
    tester,
  ) async {
    final page = await _pumpPage(tester);

    await tester.tap(_chip('Singen'));
    await tester.pumpAndSettle();
    expect(page.detector.starts, 1);
    expect(_isSelected(tester, 'Singen'), isTrue);
    expect(find.text('Sing einen Ton'), findsOneWidget);

    page.detector.frequencies.add(432);
    await tester.pumpAndSettle();
    expect(find.text('432 Hz'), findsOneWidget);
    expect(find.text('32 Cent zu tief'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Du singst 432 Hz, A, Oktave 4')),
      findsOneWidget,
    );

    page.detector.frequencies.add(441);
    await tester.pumpAndSettle();
    expect(find.text('Sauber'), findsOneWidget);

    await tester.tap(_chip('Singen'));
    await tester.pumpAndSettle();
    expect(page.detector.stops, 1);
    expect(find.text('Sauber'), findsNothing);
  });

  testWidgets('ohne Mikrofonerlaubnis erscheint ein Hinweis', (tester) async {
    final page = await _pumpPage(tester);
    page.detector.startResult = TuningMicrophoneStart.permissionDenied;

    await tester.tap(_chip('Singen'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Zugriff auf das Mikrofon'), findsOneWidget);
    expect(_isSelected(tester, 'Singen'), isFalse);
    expect(find.text('Sing einen Ton'), findsNothing);
  });

  testWidgets(
    'solange die Stimmgabel laut klingt, pausiert die Gesangsanzeige',
    (tester) async {
      final page = await _pumpPage(tester);
      await tester.tap(_chip('Singen'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
      await tester.pump();
      expect(page.player.plays.single.volume, 1);
      expect(find.text('Stimmgabel klingt …'), findsOneWidget);

      page.detector.frequencies.add(440);
      await tester.pump();
      expect(find.text('Sauber'), findsNothing);

      // Bei A4 fällt der Ton nach knapp drei Sekunden unter die Stimme und
      // klingt dann rasch aus; die Anzeige wartet noch den Nachhall ab.
      await tester.pump(const Duration(seconds: 3));
      expect(page.player.fadeOuts, 1);
      page.detector.frequencies.add(440);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Stimmgabel klingt …'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Sing einen Ton'), findsOneWidget);
      expect(page.detector.smoothingResets, 1);
      expect(find.text('Zum Anschlagen antippen'), findsOneWidget);
    },
  );

  testWidgets('ohne Singen klingt die Stimmgabel voll aus', (tester) async {
    final page = await _pumpPage(tester);

    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await tester.pump(const Duration(seconds: 4));

    expect(page.player.fadeOuts, 0);
    expect(find.text('Klingt aus'), findsOneWidget);
    page.player.complete();
    await tester.pumpAndSettle();
    expect(find.text('Zum Anschlagen antippen'), findsOneWidget);
  });

  testWidgets(
    'wer beim leisen Nachklang Singen einschaltet, lässt die Gabel ausklingen',
    (tester) async {
      final page = await _pumpPage(tester);
      await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
      await tester.pump(const Duration(seconds: 3));
      expect(page.player.fadeOuts, 0);

      await tester.tap(_chip('Singen'));
      await tester.pump();
      expect(page.player.fadeOuts, 1);
      expect(find.text('Stimmgabel klingt …'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Sing einen Ton'), findsOneWidget);
    },
  );

  testWidgets('auch auf kleinen Displays passt alles ohne Überlauf', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(640, 1136)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final page = await _pumpPage(tester);
    await page.holdPhone();
    await tester.tap(_chip('Singen'));
    await tester.pumpAndSettle();
    page.detector.frequencies.add(466.16);
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('466 Hz'), findsOneWidget);
  });
}
