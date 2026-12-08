import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/time/app_clock.dart';
import '../../../../core/time/app_date_time.dart';

typedef ScheduleLiveActivityNotificationHandler = Future<void> Function(
  String payload,
);

/// Plant lokale Notifications für Ablaufplan-Segmentstarts (heute + morgen).
class ScheduleLiveActivityLocalScheduler {
  ScheduleLiveActivityLocalScheduler({
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'schedule_live_activity';
  static const String channelName = 'Ablaufplan';
  static const String payloadType = 'schedule_live_activity_local';

  final FlutterLocalNotificationsPlugin _plugin;
  ScheduleLiveActivityNotificationHandler? _onPayload;
  bool _initialized = false;

  static const String endPayloadMarker = 'end';

  static int notificationIdFor(String eventId, String scheduleId) {
    return Object.hash(eventId, scheduleId) & 0x7fffffff;
  }

  static int notificationIdForDayEnd(String eventId) {
    return Object.hash('schedule_day_end', eventId) & 0x7fffffff;
  }

  Future<void> init({
    required ScheduleLiveActivityNotificationHandler onPayload,
  }) async {
    _onPayload = onPayload;
    if (_initialized) return;

    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
    } catch (_) {
      tz.setLocalLocation(tz.local);
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    // Permission is requested explicitly after the notification onboarding.
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      ),
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse:
          scheduleLiveActivityNotificationTapBackground,
    );

    if (Platform.isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: 'Startet die Ablaufplan-Live-Activity zur Segmentzeit',
              importance: Importance.low,
              playSound: false,
            ),
          );
    }

    _initialized = true;
  }

  void _onNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    unawaited(_onPayload?.call(payload));
  }

  /// Entfernt alle geplanten Ablaufplan-Benachrichtigungen.
  Future<void> cancelAll() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
  }

  Future<void> rescheduleSegments({
    required List<({String eventId, String scheduleId, DateTime start})>
        segments,
    List<({String eventId, DateTime start})> eventStarts = const [],
  }) async {
    if (!_initialized) return;

    await _plugin.cancelAll();

    final now = AppClock.now();
    final rangeEnd = AppDateTime.addLocalCalendarDays(
      AppDateTime.localDay(now),
      2,
    );

    for (final segment in segments) {
      await _scheduleStartNotification(
        eventId: segment.eventId,
        scheduleId: segment.scheduleId,
        start: segment.start,
        now: now,
        rangeEnd: rangeEnd,
      );
    }

    for (final eventStart in eventStarts) {
      await _scheduleStartNotification(
        eventId: eventStart.eventId,
        scheduleId: eventStart.eventId,
        start: eventStart.start,
        now: now,
        rangeEnd: rangeEnd,
      );
    }
  }

  Future<void> _scheduleStartNotification({
    required String eventId,
    required String scheduleId,
    required DateTime start,
    required DateTime now,
    required DateTime rangeEnd,
  }) async {
    final localStart = AppDateTime.toLocal(start);
    if (!localStart.isAfter(now)) return;
    if (!localStart.isBefore(rangeEnd)) return;

    // Das System plant nach der echten Uhr (Studienzeit R12).
    final tzTime = tz.TZDateTime.from(AppClock.toRealTime(localStart), tz.local);
    final id = notificationIdFor(eventId, scheduleId);
    final payload = '$eventId|$scheduleId';

    try {
      await _plugin.zonedSchedule(
        id,
        null,
        null,
        tzTime,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            silent: true,
            channelShowBadge: false,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: false,
            presentSound: false,
            presentBadge: false,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[LiveActivity] schedule failed: $e\n$st');
      }
    }
  }

  Future<void> rescheduleDayEnds({
    required List<({String eventId, DateTime end})> ends,
  }) async {
    if (!_initialized) return;

    final now = AppClock.now();
    final rangeEnd = AppDateTime.addLocalCalendarDays(
      AppDateTime.localDay(now),
      2,
    );

    for (final entry in ends) {
      final localEnd = AppDateTime.toLocal(entry.end);
      if (!localEnd.isAfter(now)) continue;
      if (!localEnd.isBefore(rangeEnd)) continue;

      final tzTime = tz.TZDateTime.from(
        AppClock.toRealTime(localEnd),
        tz.local,
      );
      final id = notificationIdForDayEnd(entry.eventId);
      final payload = '${entry.eventId}|$endPayloadMarker';

      try {
        await _plugin.zonedSchedule(
          id,
          null,
          null,
          tzTime,
          NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              channelName,
              importance: Importance.low,
              priority: Priority.low,
              playSound: false,
              silent: true,
              channelShowBadge: false,
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: false,
              presentSound: false,
              presentBadge: false,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: payload,
        );
      } catch (e, st) {
        if (kDebugMode) {
          debugPrint('[LiveActivity] day-end schedule failed: $e\n$st');
        }
      }
    }
  }
}

@pragma('vm:entry-point')
void scheduleLiveActivityNotificationTapBackground(NotificationResponse response) {
  // Background tap — Coordinator wird beim nächsten App-Start synchronisiert.
  if (kDebugMode) {
    debugPrint('[LiveActivity] background notification: ${response.payload}');
  }
}
