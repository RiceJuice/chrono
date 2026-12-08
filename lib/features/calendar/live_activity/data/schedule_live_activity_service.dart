import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:live_activities/live_activities.dart';
import 'package:live_activities/models/activity_update.dart';

import 'package:live_activities/models/url_scheme_data.dart';

import '../../../../core/time/app_clock.dart';
import '../domain/schedule_live_activity_snapshot.dart';
import '../live_activity_constants.dart';
import 'live_activity_study_time.dart';

/// Wrapper um das live_activities-Plugin.
class ScheduleLiveActivityService {
  ScheduleLiveActivityService({LiveActivities? plugin})
    : _plugin = plugin ?? LiveActivities();

  final LiveActivities _plugin;
  bool _initialized = false;

  StreamSubscription<ActivityUpdate>? _activitySub;
  StreamSubscription<String>? _pushToStartSub;
  StreamSubscription<UrlSchemeData>? _urlSchemeSub;

  void Function(String token)? onLiveActivityPushToken;
  void Function(String token)? onPushToStartToken;
  void Function(UrlSchemeData data)? onUrlScheme;

  /// Zuletzt gemeldeter Push-to-Start-Token. Unter einer Studienzeit hält
  /// die App ihn zurück und meldet ihn nach „Echte Zeit“ erneut (R12).
  String? get lastPushToStartToken => _lastPushToStartToken;
  String? _lastPushToStartToken;

  /// Update-Token einer Studien-Activity (ID mit Prefix `study_`), damit das
  /// Backend sie bei gesperrtem Handy aktualisieren kann (R12).
  void Function(String systemActivityId, String token)? onStudyActivityToken;

  /// ActivityKit-ID (vom Plugin) -> ID der Studien-Activity.
  final Map<String, String> _studyIdByActivityId = {};

  /// Tokens, die vor der Rückmeldung des Plugins zur Activity ankamen.
  final Map<String, String> _pendingStudyTokens = {};

  static bool get supportsLiveActivities =>
      debugSupportsLiveActivities ??
      (!kIsWeb && (Platform.isIOS || Platform.isAndroid));

  /// Nur für Tests: Plattformprüfung ersetzen.
  @visibleForTesting
  static bool? debugSupportsLiveActivities;

  Future<bool> init() async {
    if (!supportsLiveActivities) return false;
    if (_initialized) return true;

    // The plugin would otherwise open the Android notification permission
    // dialog right after sign-in. The onboarding asks for it explicitly on
    // its "Mitteilungen erlauben" step instead.
    await _plugin.init(
      appGroupId: kLiveActivityAppGroupId,
      urlScheme: kLiveActivityUrlScheme,
      requestAndroidNotificationPermission: false,
    );

    _activitySub = _plugin.activityUpdateStream.listen((update) {
      update.map(
        active: (activity) {
          final token = activity.activityToken;
          if (token.isNotEmpty) {
            onLiveActivityPushToken?.call(token);
            _handleStudyToken(activity.activityId, token);
          }
        },
        ended: (_) {},
        stale: (_) {},
        unknown: (_) {},
      );
    });

    _pushToStartSub = _plugin.pushToStartTokenUpdateStream.listen((token) {
      if (token.isNotEmpty) {
        _lastPushToStartToken = token;
        onPushToStartToken?.call(token);
      }
    });

    _urlSchemeSub = _plugin.urlSchemeStream().listen((data) {
      onUrlScheme?.call(data);
    });

    _initialized = true;
    return true;
  }

  Future<bool> areActivitiesEnabled() async {
    if (!supportsLiveActivities || !_initialized) return false;
    try {
      return await _plugin.areActivitiesEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<String?> createOrUpdate(ScheduleLiveActivitySnapshot snapshot) async {
    return createOrUpdatePayload(
      snapshot.customId,
      snapshot.toActivityPayload(),
    );
  }

  Future<String?> createOrUpdatePayload(
    String customId,
    Map<String, dynamic> payload,
  ) async {
    if (!supportsLiveActivities || !_initialized) return null;
    final simulated = AppClock.isSimulated;
    // Ablaufplan-Activities startet die App nur unter einer Studienzeit
    // (R12); ohne Studienzeit startet sie wie bisher nur den Stundenplan.
    if (payload['kind'] != 'timetable' && !simulated) return null;
    try {
      final systemId = liveActivitySystemId(customId, simulated: simulated);
      final activityId = await _plugin.createOrUpdateActivity(
        systemId,
        liveActivityPayloadForSystem(payload, AppClock.offset),
      );
      // Beim Anlegen liefert das Plugin die ActivityKit-ID.
      if (simulated && activityId is String && activityId.isNotEmpty) {
        _rememberStudyActivity(activityId, systemId);
      }
      return activityId is String ? activityId : null;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[LiveActivity] createOrUpdate failed: $e\n$st');
      }
      return null;
    }
  }

  void _rememberStudyActivity(String activityId, String systemId) {
    _studyIdByActivityId[activityId] = systemId;
    final pending = _pendingStudyTokens.remove(activityId);
    if (pending != null) onStudyActivityToken?.call(systemId, pending);
  }

  void _handleStudyToken(String activityId, String token) {
    if (!AppClock.isSimulated) return;
    final systemId = _studyIdByActivityId[activityId];
    if (systemId == null) {
      _pendingStudyTokens[activityId] = token;
      return;
    }
    onStudyActivityToken?.call(systemId, token);
  }

  Future<void> end(String customId) async {
    if (!supportsLiveActivities || !_initialized) return;
    try {
      await _plugin.endActivity(
        liveActivitySystemId(customId, simulated: AppClock.isSimulated),
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[LiveActivity] end failed: $e\n$st');
      }
    }
  }

  Future<void> endAll() async {
    if (!supportsLiveActivities || !_initialized) return;
    try {
      await _plugin.endAllActivities();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await _activitySub?.cancel();
    await _pushToStartSub?.cancel();
    await _urlSchemeSub?.cancel();
    _activitySub = null;
    _pushToStartSub = null;
    _urlSchemeSub = null;
    if (_initialized) {
      await _plugin.dispose();
      _initialized = false;
    }
  }
}
