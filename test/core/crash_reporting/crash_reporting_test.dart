import 'package:chronoapp/core/crash_reporting/crash_reporting.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CrashReporting.isPlatformSupported', () {
    test('unterstuetzt iOS, Android und macOS', () {
      for (final p in [
        TargetPlatform.iOS,
        TargetPlatform.android,
        TargetPlatform.macOS,
      ]) {
        expect(
          CrashReporting.isPlatformSupported(isWeb: false, platform: p),
          isTrue,
          reason: '$p',
        );
      }
    });

    test('nicht auf Windows, Linux, Fuchsia', () {
      for (final p in [
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.fuchsia,
      ]) {
        expect(
          CrashReporting.isPlatformSupported(isWeb: false, platform: p),
          isFalse,
          reason: '$p',
        );
      }
    });

    test('nie im Web, auch nicht mit mobiler Plattform', () {
      expect(
        CrashReporting.isPlatformSupported(
          isWeb: true,
          platform: TargetPlatform.iOS,
        ),
        isFalse,
      );
    });
  });

  group('CrashReporting.shouldActivate', () {
    test('braucht initialisiertes Firebase', () {
      expect(
        CrashReporting.shouldActivate(
          isWeb: false,
          platform: TargetPlatform.android,
          firebaseInitialized: false,
        ),
        isFalse,
      );
      expect(
        CrashReporting.shouldActivate(
          isWeb: false,
          platform: TargetPlatform.android,
          firebaseInitialized: true,
        ),
        isTrue,
      );
    });

    test('unterstuetzte Plattform ist Voraussetzung', () {
      expect(
        CrashReporting.shouldActivate(
          isWeb: true,
          platform: TargetPlatform.android,
          firebaseInitialized: true,
        ),
        isFalse,
      );
    });
  });

  test('Sammlung ist in Debug aus, sonst an', () {
    expect(CrashReporting.collectionEnabledFor(isDebug: true), isFalse);
    expect(CrashReporting.collectionEnabledFor(isDebug: false), isTrue);
  });
}
