import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../../features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart';
import '../../features/calendar/timetable_live_activity/data/timetable_live_activity_service.dart';

/// Muss Top-Level-Funktion sein (Firebase-Anforderung).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!DefaultFirebaseOptions.isConfigured) return;

  final data = message.data;
  if (data['type'] == 'timetable_live_activity') {
    // Braucht kein Firebase.initializeApp: nur die lokale Benachrichtigung.
    await applyTimetableLiveActivityPush(
      data.map((k, v) => MapEntry(k, v.toString())),
    );
    return;
  }

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  if (data['type'] == 'schedule_live_activity') {
    await ScheduleLiveActivityCoordinator.instance?.handleFcmData(
      data.map((k, v) => MapEntry(k, v.toString())),
    );
    return;
  }

  if (kDebugMode) {
    debugPrint(
      '[FCM] background message: ${message.notification?.title}',
    );
  }
}
