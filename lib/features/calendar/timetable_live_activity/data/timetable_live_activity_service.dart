import 'dart:convert';
import 'dart:io' show Platform;

import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_service.dart';
import 'package:chronoapp/features/calendar/live_activity/live_activity_constants.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_snapshot.dart';
import 'package:flutter/foundation.dart';
import 'package:live_activities/live_activities.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wrapper für Stundenplan-Live-Activities (teilt Plugin-Init mit Ablaufplan).
class TimetableLiveActivityService {
  TimetableLiveActivityService({ScheduleLiveActivityService? sharedService})
      : _sharedService = sharedService ?? ScheduleLiveActivityService();

  final ScheduleLiveActivityService _sharedService;

  Future<bool> init() => _sharedService.init();

  Future<bool> areActivitiesEnabled() => _sharedService.areActivitiesEnabled();

  Future<String?> createOrUpdate(TimetableLiveActivitySnapshot snapshot) {
    return _sharedService.createOrUpdatePayload(
      snapshot.customId,
      snapshot.toActivityPayload(),
    );
  }

  Future<void> end(String customId) => _sharedService.end(customId);

  set onLiveActivityPushToken(void Function(String token)? handler) {
    _sharedService.onLiveActivityPushToken = handler;
  }

  set onPushToStartToken(void Function(String token)? handler) {
    _sharedService.onPushToStartToken = handler;
  }

  set onUrlScheme(void Function(dynamic data)? handler) {
    _sharedService.onUrlScheme = handler;
  }
}

/// Android im Hintergrund: Server-Push (Stundenplan oder Ablaufplan) direkt
/// auf die Live-Activity-Benachrichtigung anwenden, ohne die App zu starten.
/// iOS erhält diese Pushes über ActivityKit und braucht das nicht.
Future<void> applyLiveActivityPush(Map<String, String> data) async {
  if (kIsWeb || !Platform.isAndroid) return;
  final activityId = data['activity-id'];
  final rawState = data['content-state'];
  if (activityId == null || rawState == null) return;
  // Unter einer Studienzeit keine Server-Pushes mit echter Zeit anwenden (R12).
  if (await _studyTimeActive()) return;

  try {
    final plugin = LiveActivities();
    await plugin.init(
      appGroupId: kLiveActivityAppGroupId,
      urlScheme: kLiveActivityUrlScheme,
      requestAndroidNotificationPermission: false,
    );
    if (data['event'] == 'end') {
      await plugin.endActivity(activityId);
      return;
    }
    final state = jsonDecode(rawState);
    if (state is Map) {
      await plugin.createOrUpdateActivity(
        activityId,
        Map<String, dynamic>.from(state),
      );
    }
  } catch (e, st) {
    if (kDebugMode) {
      debugPrint('[TimetableLiveActivity] push apply failed: $e\n$st');
    }
  }
}

/// Liest die Studienzeit direkt aus dem Speicher: Im Hintergrund-Isolate ist
/// die App-Uhr nicht geladen.
Future<bool> _studyTimeActive() async {
  try {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    return (preferences.getInt(kStudyTimeOffsetPreferenceKey) ?? 0) != 0;
  } catch (_) {
    return false;
  }
}
