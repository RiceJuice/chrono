import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart';
import '../../features/calendar/timetable_live_activity/presentation/timetable_live_activity_coordinator.dart';
import '../../features/login/presentation/services/guardian_link_bootstrap.dart';
import 'push_device_repository.dart';

typedef GuardianLinkPushHandler = void Function(Map<String, String> data);

/// FCM-Token holen und in Supabase persistieren (nur mobile Plattformen).
class PushNotificationService {
  PushNotificationService({
    FirebaseMessaging? messaging,
    PushDeviceRepository? tokenRepository,
    GuardianLinkPushHandler? onGuardianLinkPush,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _tokenRepository = tokenRepository ?? PushDeviceRepository(),
       _onGuardianLinkPush =
           onGuardianLinkPush ?? GuardianLinkBootstrap.handlePushPayload;

  final FirebaseMessaging _messaging;
  final PushDeviceRepository _tokenRepository;
  final GuardianLinkPushHandler _onGuardianLinkPush;

  /// Reiht Registrieren und Widerrufen hintereinander: Sonst könnte das
  /// Widerrufen einen Token treffen, der gerade für das neue Konto gespeichert
  /// wird.
  static Future<void> _queue = Future<void>.value();

  static bool get supportsPush =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> registerListeners() async {
    if (!supportsPush) return;

    _messaging.onTokenRefresh.listen((token) async {
      await _persistToken(token);
    });

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleOpenedMessage);

    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      _handleOpenedMessage(initial);
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final data = _stringifyData(message.data);
    if (_handleGuardianLinkData(data)) return;
    if (data['type'] == 'schedule_live_activity') {
      unawaited(ScheduleLiveActivityCoordinator.instance?.handleFcmData(data));
      return;
    }
    if (data['type'] == 'timetable_live_activity') {
      unawaited(TimetableLiveActivityCoordinator.instance?.handleFcmData(data));
      return;
    }
    if (kDebugMode) {
      debugPrint('[FCM] foreground: ${message.notification?.title}');
    }
  }

  void _handleOpenedMessage(RemoteMessage message) {
    final data = _stringifyData(message.data);
    if (_handleGuardianLinkData(data)) return;
    if (data['type'] == 'schedule_live_activity') {
      unawaited(ScheduleLiveActivityCoordinator.instance?.handleFcmData(data));
      return;
    }
    if (data['type'] == 'timetable_live_activity') {
      unawaited(TimetableLiveActivityCoordinator.instance?.handleFcmData(data));
    }
  }

  bool _handleGuardianLinkData(Map<String, String> data) {
    final type = data['type'];
    if (type != 'guardian_link_request' &&
        type != 'guardian_link_confirmed' &&
        type != 'guardian_link_rejected') {
      return false;
    }
    _onGuardianLinkPush(data);
    return true;
  }

  Map<String, String> _stringifyData(Map<String, dynamic> data) {
    return data.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> syncTokenForCurrentUser({bool requestPermission = false}) async {
    if (!supportsPush) return;
    await _enqueue(() => _syncToken(requestPermission: requestPermission));
  }

  /// Macht den Token ungültig, falls er auf dem Server noch einem hier
  /// abgemeldeten Konto gehört. Braucht Netz, sonst später erneut aufrufen.
  Future<void> revokeOrphanedToken() async {
    if (!supportsPush) return;
    await _enqueue(_revokeOrphanedToken);
  }

  static Future<void> _enqueue(Future<void> Function() step) {
    final run = _queue.then((_) => step());
    _queue = run.catchError((_) {});
    return run;
  }

  /// Bewusst ohne Timeout: Er bricht `deleteToken` nicht ab, und ein spät
  /// durchlaufender Aufruf träfe den neuen Token des nächsten Kontos.
  Future<void> _revokeOrphanedToken() =>
      _tokenRepository.revokeOrphanedRegistration(_deleteToken);

  Future<void> _deleteToken() async {
    if (Platform.isIOS) {
      // deleteToken scheitert, solange iOS kurz nach dem Start noch keinen
      // APNs-Token geliefert hat.
      for (var i = 0; i < 5; i++) {
        if (await _messaging.getAPNSToken() != null) break;
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    await _messaging.deleteToken();
  }

  Future<void> _syncToken({required bool requestPermission}) async {
    // Background sync must never open the system permission dialog.
    final settings = requestPermission
        ? await _messaging.requestPermission(
            alert: true,
            badge: true,
            sound: true,
          )
        : await _messaging.getNotificationSettings();

    // Auch ohne Mitteilungsrecht: Live Activities des vorherigen Kontos kämen
    // sonst weiter an.
    await _revokeOrphanedToken();

    final authorized =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;

    if (!authorized) {
      if (kDebugMode) {
        debugPrint(
          '[FCM] permission not granted: ${settings.authorizationStatus}',
        );
      }
      return;
    }

    if (Platform.isIOS) {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    final token = await _messaging.getToken();
    if (token == null || token.isEmpty) return;
    await _persistToken(token);
  }

  Future<void> clearTokenOnLogout() =>
      _tokenRepository.clearTokenForCurrentDevice();

  Future<void> _persistToken(String token) async {
    try {
      await _tokenRepository.saveToken(token);
      if (kDebugMode) {
        debugPrint('[FCM] token saved (${token.length} chars)');
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[FCM] token save failed: $e\n$st');
      }
    }
  }
}
