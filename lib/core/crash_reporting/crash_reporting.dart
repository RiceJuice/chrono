import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Crash-Reporting ueber Firebase Crashlytics.
///
/// Es werden bewusst keine personenbezogenen Daten gesetzt (kein
/// `setUserIdentifier`, keine Namen, E-Mails oder Profil-IDs), da auch Kinder
/// die App nutzen.
class CrashReporting {
  CrashReporting._();

  /// Crashlytics gibt es nur auf iOS, Android und macOS (nicht Web, Windows,
  /// Linux).
  static bool isPlatformSupported({
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    if (isWeb) return false;
    switch (platform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return true;
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return false;
    }
  }

  /// Aktiv nur auf unterstuetzten Plattformen und mit initialisiertem Firebase.
  static bool shouldActivate({
    required bool isWeb,
    required TargetPlatform platform,
    required bool firebaseInitialized,
  }) =>
      firebaseInitialized &&
      isPlatformSupported(isWeb: isWeb, platform: platform);

  /// In Debug-Builds wird nichts gesammelt.
  static bool collectionEnabledFor({required bool isDebug}) => !isDebug;

  static bool _installed = false;

  /// Wird nach `Firebase.initializeApp` aufgerufen. Fehler hier duerfen den
  /// App-Start nie verhindern.
  static Future<void> install() async {
    if (_installed) return;
    if (!shouldActivate(
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
      firebaseInitialized: Firebase.apps.isNotEmpty,
    )) {
      return;
    }
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(
        collectionEnabledFor(isDebug: kDebugMode),
      );

      final previousFlutterOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (previousFlutterOnError != null) {
          previousFlutterOnError(details);
        } else {
          FlutterError.presentError(details);
        }
        crashlytics.recordFlutterFatalError(details);
      };

      final previousPlatformOnError = PlatformDispatcher.instance.onError;
      PlatformDispatcher.instance.onError = (error, stack) {
        if (kDebugMode) {
          debugPrint('[Crash] Unhandled error: $error\n$stack');
        }
        crashlytics.recordError(error, stack, fatal: true);
        return previousPlatformOnError?.call(error, stack) ?? true;
      };
      _installed = true;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[Crash] Crashlytics setup failed: $e\n$st');
      }
    }
  }
}
