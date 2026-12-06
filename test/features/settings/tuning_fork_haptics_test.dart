import 'package:chronoapp/features/settings/presentation/services/tuning_fork_haptics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<MethodCall> calls;
  late List<MethodCall> nativeCalls;

  /// Antwortet die native Stimmgabel-Haptik mit [played], oder fehlt sie
  /// ganz, wenn [played] null ist.
  void mockNative(bool? played) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          tuningForkHapticsChannel,
          played == null
              ? null
              : (call) async {
                  nativeCalls.add(call);
                  return call.method == 'stop' ? null : played;
                },
        );
  }

  setUp(() {
    calls = [];
    nativeCalls = [];
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    mockNative(null);
  });

  List<Object?> haptics() => [
    for (final call in calls)
      if (call.method.startsWith('HapticFeedback'))
        call.arguments ?? call.method,
  ];

  testWidgets('der Anschlag spielt die eigene Stimmgabel-Haptik', (
    tester,
  ) async {
    mockNative(true);
    final forkHaptics = TuningForkHaptics()
      ..strike(level: 0.7, decaySeconds: 1.3);
    await tester.pump();

    expect(nativeCalls.single.method, 'strike');
    expect(nativeCalls.single.arguments, {'level': 0.7, 'decaySeconds': 1.3});
    // Die Standardimpulse würden die eigene Haptik nur stören.
    await tester.pump(const Duration(seconds: 2));
    expect(haptics(), isEmpty);

    forkHaptics.stop();
    await tester.pump();
    expect(nativeCalls.last.method, 'stop');
  });

  testWidgets('ohne eigene Haptik vibriert der Anschlag kräftig und klingt '
      'fühlbar ab', (tester) async {
    mockNative(false);
    final forkHaptics = TuningForkHaptics()..strike();
    await tester.pump();
    expect(haptics().take(2), [
      'HapticFeedbackType.heavyImpact',
      'HapticFeedback.vibrate',
    ]);

    await tester.pump(const Duration(seconds: 2));
    final pulses = haptics().skip(2).toList();
    expect(pulses.length, greaterThanOrEqualTo(10));
    expect(pulses.first, 'HapticFeedbackType.heavyImpact');
    expect(pulses.last, 'HapticFeedbackType.lightImpact');

    // Danach fragt die Gabel nicht erneut nach der eigenen Haptik.
    nativeCalls.clear();
    forkHaptics.strike();
    await tester.pump();
    expect(nativeCalls, isEmpty);
    forkHaptics.stop();
  });

  testWidgets('fehlt der native Kanal ganz, greifen die Standardimpulse', (
    tester,
  ) async {
    final forkHaptics = TuningForkHaptics();
    // Die Antwort der fehlenden Plattformseite kommt erst in echter Zeit.
    await tester.runAsync(() async {
      forkHaptics.strike();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(haptics(), contains('HapticFeedback.vibrate'));
    forkHaptics.stop();
  });

  testWidgets('stop beendet das Nachschwingen', (tester) async {
    mockNative(false);
    final forkHaptics = TuningForkHaptics()..strike();
    await tester.pump(const Duration(milliseconds: 100));
    forkHaptics.stop();
    final count = haptics().length;
    await tester.pump(const Duration(seconds: 2));
    expect(haptics(), hasLength(count));
  });

  testWidgets('jedes Hertz ist zu spüren, Zehner und Töne stärker', (
    tester,
  ) async {
    TuningForkHaptics()
      ..frequencyStep(441, onPreset: false)
      ..frequencyStep(450, onPreset: false)
      ..frequencyStep(440, onPreset: true);
    await tester.pump();
    expect(haptics(), [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.heavyImpact',
    ]);
  });
}
