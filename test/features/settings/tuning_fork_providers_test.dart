import 'package:chronoapp/features/settings/presentation/providers/tuning_fork_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Anschlagen per Klopfen ist anfangs eingeschaltet', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      await container.read(tuningForkInputModeProvider.future),
      TuningForkInputMode.knocking,
    );
  });

  for (final mode in [TuningForkInputMode.singing, TuningForkInputMode.off]) {
    test('${mode.name} bleibt nach einem Neustart gespeichert', () async {
      final first = ProviderContainer();
      await first.read(tuningForkInputModeProvider.notifier).setMode(mode);
      expect(first.read(tuningForkInputModeProvider).value, mode);
      first.dispose();

      final restored = ProviderContainer();
      addTearDown(restored.dispose);
      expect(await restored.read(tuningForkInputModeProvider.future), mode);
    });
  }
}
