import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_fork_strike_detector.dart';
import 'package:chronoapp/features/settings/presentation/pages/settings_tuning_fork_page.dart';
import 'package:chronoapp/features/settings/presentation/providers/tuning_fork_providers.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:chronoapp/features/settings/presentation/widgets/settings_tuning_fork_button.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_frequency_control.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_note_selection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tuning_test_fakes.dart';

const _gravity = 9.80665;
const _motionKey = 'tuning_fork_motion_strike_enabled';
const _inputModeKey = 'tuning_fork_input_mode';

class _Harness {
  _Harness(this.tester);

  final WidgetTester tester;
  final sensor = StreamController<AccelerationSample>.broadcast();
  final player = FakeTuningTonePlayer();
  final detector = FakeTuningPitchDetector();
  var _sensorTime = Duration.zero;

  /// Die Uhr der Gabel läuft mit der simulierten Zeit des Tests.
  late final _origin = tester.binding.clock.now();

  Future<void> pump({
    Map<String, Object> preferences = const {},
    Widget app = const MaterialApp(home: SettingsTuningForkPage()),
  }) async {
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
          tuningForkClockProvider.overrideWithValue(
            () => tester.binding.clock.now().difference(_origin),
          ),
          tuningPitchDetectorFactoryProvider.overrideWithValue(() => detector),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Ein ruhig gehaltenes Handy, auf Wunsch mit einem Klopfer der Stärke
  /// [strength] (Spitzenwert in g).
  Future<void> holdPhone({
    bool knock = false,
    int samples = 40,
    double strength = 3,
  }) async {
    for (var i = 0; i < samples; i++) {
      final knockMs = 10.0 * i - 203;
      final pulse = knock && knockMs >= 0 && knockMs <= 15
          ? strength * math.sin(math.pi * knockMs / 15)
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

/// Lässt die Zeit in kleinen Schritten vergehen, damit auch Animationen
/// ablaufen, die mehrere Bilder brauchen.
Future<void> _elapse(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var passed = Duration.zero; passed < total; passed += step) {
    await tester.pump(step);
  }
}

Finder _chip(String label) => find.widgetWithText(FilterChip, label);

bool _isSelected(WidgetTester tester, String label) =>
    tester.widget<FilterChip>(_chip(label)).selected;

void main() {
  testWidgets(
    'Wischen auf der Hertz-Anzeige ändert den Klang in ganzen Hertz',
    (tester) async {
      final page = await _pumpPage(tester);
      final control = find.byType(TuningFrequencyControl);
      final glass = find.descendant(
        of: control,
        matching: find.byType(AnimatedOpacity),
      );
      final fork = find.bySemanticsLabel('Stimmgabel anschlagen');
      double frequency() =>
          tester.widget<TuningFrequencyControl>(control).frequency;
      double glassOpacity() => tester.widget<AnimatedOpacity>(glass).opacity;
      double arrowOpacity(IconData icon) => tester
          .widget<Icon>(
            find.descendant(of: control, matching: find.byIcon(icon)),
          )
          .color!
          .a;

      await tester.tap(find.text('440 Hz'));
      await tester.pumpAndSettle();
      expect(frequency(), 440);
      expect(glassOpacity(), 0);
      expect(arrowOpacity(Icons.chevron_left_rounded), greaterThan(0));
      expect(arrowOpacity(Icons.chevron_right_rounded), greaterThan(0));

      final gesture = await tester.startGesture(tester.getCenter(control));
      await tester.pump();
      expect(glassOpacity(), 0);
      await gesture.moveBy(const Offset(28, 0));
      await tester.pump();
      expect(glassOpacity(), 1);
      await tester.pump(const Duration(milliseconds: 170));
      expect(arrowOpacity(Icons.chevron_left_rounded), 0);
      expect(arrowOpacity(Icons.chevron_right_rounded), 0);
      final start = frequency();

      await gesture.moveBy(const Offset(8, 0));
      await tester.pump();
      expect(frequency(), start + 1);
      final afterRight = frequency();
      await gesture.moveBy(const Offset(-16, 0));
      await tester.pump();
      final customFrequency = frequency();
      expect(customFrequency, afterRight - 2);
      expect(find.textContaining(' Hz'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(glassOpacity(), 0);
      expect(arrowOpacity(Icons.chevron_left_rounded), greaterThan(0));
      expect(arrowOpacity(Icons.chevron_right_rounded), greaterThan(0));

      await tester.tap(fork);
      await tester.pump();
      expect(page.player.plays.single.frequency, customFrequency);

      await tester.ensureVisible(find.text('C'));
      await tester.tap(find.text('C'));
      await tester.pumpAndSettle();
      expect(frequency(), closeTo(261.63, 0.01));

      final presetGesture = await tester.startGesture(
        tester.getCenter(control),
      );
      await presetGesture.moveBy(const Offset(28, 0));
      await presetGesture.moveBy(const Offset(8, 0));
      await presetGesture.up();
      await tester.pumpAndSettle();
      expect(frequency(), 262);
    },
  );

  testWidgets('senkrechtes Wischen ändert die Hertz-Zahl nicht', (
    tester,
  ) async {
    await _pumpPage(tester);

    await tester.drag(find.text('440 Hz'), const Offset(0, -80));
    await tester.pumpAndSettle();

    expect(find.text('440 Hz'), findsOneWidget);
  });

  testWidgets('Grundton und Tonvariante lassen sich nacheinander wischen', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    final carousel = find.byType(TuningPitchCarousel);
    final c = tester.getCenter(find.text('C'));
    final g = tester.getCenter(find.text('G'));

    final gesture = await tester.startGesture(c);
    await gesture.moveTo(g);
    await tester.pump();
    expect(carousel, findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(carousel, findsOneWidget);
    expect(find.text('G4').hitTestable(), findsOneWidget);

    final cellWidth = tester.getSize(carousel).width * 0.34;
    await tester.timedDrag(
      carousel,
      Offset(-cellWidth, 0),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    expect(find.text('G♯4').hitTestable(), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await tester.pump();
    expect(page.player.plays.single.frequency, closeTo(415.30, 0.01));

    await tester.tap(find.text('G♭5').hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await tester.pump();
    expect(page.player.plays.last.frequency, closeTo(739.99, 0.01));

    await tester.tap(find.text('Ton wechseln'));
    await tester.pumpAndSettle();
    expect(find.byType(TuningNotePicker), findsOneWidget);
  });

  testWidgets('ganze Hertz zentrieren den passenden Preset-Ton', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    final control = find.byType(TuningFrequencyControl);
    final carousel = find.byType(TuningPitchCarousel);

    Future<void> swipeTo(double steps) async {
      final gesture = await tester.startGesture(tester.getCenter(control));
      await gesture.moveBy(Offset(steps.isNegative ? -28 : 28, 0));
      await gesture.moveBy(Offset(steps * 8, 0));
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await swipeTo(-48);
    expect(find.text('392 Hz'), findsOneWidget);
    expect(
      tester.getCenter(find.text('G4')).dx,
      closeTo(tester.getCenter(carousel).dx, 0.5),
    );

    await swipeTo(23);
    expect(find.text('415 Hz'), findsOneWidget);
    expect(
      tester.getCenter(find.text('G♯4')).dx,
      closeTo(tester.getCenter(carousel).dx, 0.5),
    );
    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await tester.pump();
    expect(page.player.plays.single.frequency, 415);
  });

  testWidgets('beim Tabwechsel verstummt die Gabel und der Sensor ruht', (
    tester,
  ) async {
    final page = _Harness(tester);
    addTearDown(page.dispose);
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => Scaffold(
            body: shell,
            bottomNavigationBar: Row(
              children: [
                for (final (index, label) in [
                  'Kalender',
                  'Aufgaben',
                  'Einstellungen',
                ].indexed)
                  TextButton(
                    onPressed: () => shell.goBranch(index),
                    child: Text(label),
                  ),
              ],
            ),
          ),
          branches: [
            for (final path in ['/calendar', '/homework', '/settings'])
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: path,
                    builder: (_, _) => path == '/settings'
                        ? const Scaffold(body: SettingsTuningForkButton())
                        : const Scaffold(),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await page.pump(app: MaterialApp.router(routerConfig: router));
    await tester.tap(find.bySemanticsLabel('Stimmgabel öffnen'));
    await tester.pumpAndSettle();
    expect(page.sensor.hasListener, isTrue);
    await page.holdPhone(knock: true);
    expect(page.player.plays, hasLength(1));

    for (final tab in ['Kalender', 'Aufgaben']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(page.sensor.hasListener, isFalse);
      await page.holdPhone(knock: true);
      expect(page.player.plays, hasLength(1));
    }
    expect(page.player.stops, 1);
    expect(page.player.disposed, isFalse);

    await tester.tap(find.text('Einstellungen'));
    await tester.pumpAndSettle();
    expect(page.sensor.hasListener, isTrue);
    await page.holdPhone(knock: true);
    expect(page.player.plays, hasLength(2));
  });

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
    expect(play.volume, inExclusiveRange(0.3, 0.5));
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
    expect(preferences.getString(_inputModeKey), 'knocking');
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
    expect(_isSelected(tester, 'Klopfen'), isFalse);
    expect(page.sensor.hasListener, isFalse);
  });

  testWidgets('Singen und Klopfen wechseln Mikrofon und Sensor exklusiv', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    final singing = _chip('Singen');
    final motion = _chip('Klopfen');
    expect(_isSelected(tester, 'Klopfen'), isTrue);
    expect(page.sensor.hasListener, isTrue);

    await tester.tap(singing);
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Singen'), isTrue);
    expect(_isSelected(tester, 'Klopfen'), isFalse);
    expect(page.detector.starts, 1);
    expect(page.sensor.hasListener, isFalse);
    await page.holdPhone(knock: true);
    expect(page.player.plays, isEmpty);

    await tester.tap(motion);
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Singen'), isFalse);
    expect(_isSelected(tester, 'Klopfen'), isTrue);
    expect(page.detector.stops, 1);
    expect(page.sensor.hasListener, isTrue);
  });

  testWidgets('Singen bleibt gewählt, bis Klopfen bewusst eingestellt wird', (
    tester,
  ) async {
    await _pumpPage(tester);
    await tester.tap(_chip('Singen'));
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    final mode = preferences.getString(_inputModeKey);
    expect(mode, 'singing');

    await tester.pumpWidget(const SizedBox());
    final reopened = await _pumpPage(
      tester,
      preferences: {_inputModeKey: mode!},
    );
    expect(_isSelected(tester, 'Singen'), isTrue);
    expect(_isSelected(tester, 'Klopfen'), isFalse);
    expect(reopened.sensor.hasListener, isFalse);
    expect(reopened.detector.starts, 1);

    await tester.tap(_chip('Klopfen'));
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Klopfen'), isTrue);
    expect(_isSelected(tester, 'Singen'), isFalse);

    await tester.tap(_chip('Klopfen'));
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Klopfen'), isFalse);
    expect(_isSelected(tester, 'Singen'), isFalse);
    expect(reopened.sensor.hasListener, isFalse);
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
    await tester.ensureVisible(find.text('A'));
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('466 Hz'), findsOneWidget);
  });

  testWidgets('ein Antippen schlägt die Gabel mit voller Lautstärke an', (
    tester,
  ) async {
    final page = await _pumpPage(tester);

    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await tester.pump();

    expect(page.player.plays.single.volume, 1);
  });

  testWidgets('je fester man klopft, desto lauter klingt die Gabel', (
    tester,
  ) async {
    Future<double> volumeOf(double strength) async {
      final page = await _pumpPage(tester);
      await page.holdPhone();
      await page.holdPhone(knock: true, strength: strength);
      final volume = page.player.plays.single.volume;
      // Die Seite verschwindet, damit die nächste frisch beginnt.
      await tester.pumpWidget(const SizedBox());
      return volume;
    }

    final volumes = [
      for (final strength in [1.5, 1.8, 2.4, 3.2, 4.2, 4.8, 5.5, 7.0])
        await volumeOf(strength),
    ];

    for (var i = 1; i < volumes.length; i++) {
      expect(volumes[i], greaterThan(volumes[i - 1]), reason: '$volumes');
    }
    expect(volumes.first, inExclusiveRange(0.1, 0.2));
    expect(volumes.last, 1);
    expect(volumes.last / volumes.first, greaterThan(8));
  });

  testWidgets('zwei Klopfer hintereinander schlagen die Gabel zweimal an', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    await page.holdPhone();

    await page.holdPhone(knock: true, strength: 2.4);
    await tester.pump(const Duration(milliseconds: 250));
    await page.holdPhone(knock: true, strength: 2.4);

    expect(page.player.plays, hasLength(2));
    final first = page.player.plays[0];
    final second = page.player.plays[1];
    expect(second.frequency, first.frequency);
    // Der zweite Anschlag bringt Energie dazu: Die Gabel klingt lauter.
    expect(second.volume, greaterThan(first.volume));
    expect(second.volume, lessThanOrEqualTo(1));
  });

  testWidgets('ein zweiter Anschlag wartet nicht auf den ersten Ton', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    page.player.startGate = Completer<void>();
    final fork = find.bySemanticsLabel('Stimmgabel anschlagen');

    await tester.tap(fork);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(fork);
    await tester.pump();

    expect(page.player.plays, hasLength(2));
    page.player.startGate!.complete();
    await tester.pump();
    expect(find.text('Klingt aus'), findsOneWidget);
  });

  testWidgets('ein leichter Klopfer geht im lauten Nachklang unter', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    await page.holdPhone();
    await page.holdPhone(knock: true, strength: 7);
    expect(page.player.plays.single.volume, 1);

    await page.holdPhone(knock: true, strength: 1.5);

    expect(page.player.plays, hasLength(1));
  });

  testWidgets('die Animation läuft, solange die Gabel schwingt', (
    tester,
  ) async {
    await _pumpPage(tester);
    final resting = tester.binding.transientCallbackCount;

    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await _elapse(tester, const Duration(seconds: 2));
    expect(tester.binding.transientCallbackCount, greaterThan(resting));

    // Nach dem Ausklingen steht auch die Animation still.
    await _elapse(tester, const Duration(seconds: 10));
    expect(tester.binding.transientCallbackCount, resting);
  });

  testWidgets('ein neuer Anschlag setzt die Animation fort', (tester) async {
    await _pumpPage(tester);
    final resting = tester.binding.transientCallbackCount;
    final fork = find.bySemanticsLabel('Stimmgabel anschlagen');

    await tester.tap(fork);
    await _elapse(tester, const Duration(seconds: 12));
    expect(tester.binding.transientCallbackCount, resting);

    await tester.tap(fork);
    await _elapse(tester, const Duration(seconds: 2));
    expect(tester.binding.transientCallbackCount, greaterThan(resting));
  });

  testWidgets('mit reduzierter Bewegung klingt die Gabel ohne Animation', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final page = await _pumpPage(tester);
    final resting = tester.binding.transientCallbackCount;

    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await _elapse(tester, const Duration(seconds: 2));

    expect(page.player.plays, hasLength(1));
    expect(tester.binding.transientCallbackCount, resting);
  });

  testWidgets('die Gabel zeigt sich in Ruhe, wenn der Ton zu Ende ist', (
    tester,
  ) async {
    final page = await _pumpPage(tester);
    final resting = tester.binding.transientCallbackCount;
    await tester.tap(find.bySemanticsLabel('Stimmgabel anschlagen'));
    await _elapse(tester, const Duration(seconds: 2));
    expect(tester.binding.transientCallbackCount, greaterThan(resting));

    page.player.complete();
    await _elapse(tester, const Duration(seconds: 1));

    expect(tester.binding.transientCallbackCount, resting);
    expect(find.text('Zum Anschlagen antippen'), findsOneWidget);
  });
}
