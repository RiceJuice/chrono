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
      await container.read(tuningForkMotionStrikeEnabledProvider.future),
      isTrue,
    );
  });

  test('das Ausschalten bleibt gespeichert', () async {
    final first = ProviderContainer();
    await first.read(tuningForkMotionStrikeEnabledProvider.future);
    await first
        .read(tuningForkMotionStrikeEnabledProvider.notifier)
        .setEnabled(false);
    expect(first.read(tuningForkMotionStrikeEnabledProvider).value, isFalse);
    first.dispose();

    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    expect(
      await restored.read(tuningForkMotionStrikeEnabledProvider.future),
      isFalse,
    );
  });
}
