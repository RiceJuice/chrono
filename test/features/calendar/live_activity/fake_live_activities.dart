import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:live_activities/live_activities.dart';
import 'package:live_activities/models/activity_update.dart';
import 'package:live_activities/models/url_scheme_data.dart';

/// Ersetzt das live_activities-Plugin in Tests und merkt sich die Aufrufe.
class FakeLiveActivities extends Fake implements LiveActivities {
  final created = <({String id, Map<String, dynamic> data})>[];
  final ended = <String>[];
  var endAllCount = 0;
  var enabled = true;
  final pushToStartTokens = StreamController<String>.broadcast();
  final activityUpdates = StreamController<ActivityUpdate>.broadcast();

  /// ActivityKit-ID, die das Plugin beim Anlegen zurückgibt; `null`: die
  /// übergebene ID.
  String? createdActivityId;

  /// Meldet den Update-Token einer Activity wie das Plugin.
  void emitToken(String activityId, String token) {
    activityUpdates.add(
      ActivityUpdate.fromMap({
        'activityId': activityId,
        'status': 'active',
        'token': token,
      }),
    );
  }

  @override
  Future init({
    required String appGroupId,
    String? urlScheme,
    bool requestAndroidNotificationPermission = true,
  }) async {}

  @override
  Stream<ActivityUpdate> get activityUpdateStream => activityUpdates.stream;

  @override
  Stream<String> get pushToStartTokenUpdateStream => pushToStartTokens.stream;

  @override
  Stream<UrlSchemeData> urlSchemeStream() => const Stream.empty();

  @override
  Future<bool> areActivitiesEnabled() async => enabled;

  @override
  Future createOrUpdateActivity(
    String activityId,
    Map<String, dynamic> data, {
    String? activityTag,
    bool removeWhenAppIsKilled = false,
    bool iOSEnableRemoteUpdates = true,
    Duration? staleIn,
  }) async {
    created.add((id: activityId, data: data));
    return createdActivityId ?? activityId;
  }

  @override
  Future endActivity(String activityId, {String? activityTag}) async {
    ended.add(activityId);
  }

  @override
  Future endAllActivities() async {
    endAllCount++;
  }

  @override
  Future<void> dispose({bool force = false}) async {}
}
