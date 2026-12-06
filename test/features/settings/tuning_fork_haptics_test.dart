import 'package:chronoapp/features/settings/presentation/services/tuning_fork_haptics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<MethodCall> calls;

  setUp(() {
    calls = [];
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
  });

  List<Object?> haptics() => [
    for (final call in calls)
      if (call.method.startsWith('HapticFeedback'))
        call.arguments ?? call.method,
  ];

  testWidgets('der Anschlag vibriert kräftig und klingt fühlbar ab', (
    tester,
  ) async {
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
    forkHaptics.stop();
  });

  testWidgets('stop beendet das Nachschwingen', (tester) async {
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
