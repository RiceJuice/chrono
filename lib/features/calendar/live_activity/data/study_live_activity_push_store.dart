import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/push/push_device_repository.dart';
import '../../../../core/time/app_clock.dart';
import '../domain/study_live_activity_plan.dart';
import 'live_activity_study_time.dart';

/// Studienversion R12: geplante Updates und Activity-Tokens im Backend
/// (Tabellen `study_live_activity_updates`, `study_live_activity_tokens`).
///
/// Damit kommen Stundenwechsel unter einer Studienzeit auch an, wenn die App
/// nicht läuft. Ohne Studienzeit schreibt der Store nichts.
abstract interface class StudyLiveActivityPushStore {
  /// Ersetzt die geplanten Updates der Activity [customId] (App-ID ohne
  /// Studien-Prefix).
  Future<void> replacePlan(
    String customId,
    List<StudyLiveActivityPlannedUpdate> updates,
  );

  /// Entfernt die geplanten Updates der Activity [customId].
  Future<void> removePlan(String customId);

  /// Speichert den Update-Token einer Studien-Activity ([systemActivityId]
  /// mit Prefix `study_`).
  Future<void> saveToken(String systemActivityId, String token);

  /// Entfernt alle geplanten Updates und Tokens dieses Geräts.
  Future<void> clearAll();
}

final studyLiveActivityPushStoreProvider = Provider<StudyLiveActivityPushStore>(
  (ref) => SupabaseStudyLiveActivityPushStore(),
);

class SupabaseStudyLiveActivityPushStore implements StudyLiveActivityPushStore {
  SupabaseStudyLiveActivityPushStore({
    SupabaseClient? client,
    PushDeviceRepository? pushDeviceRepository,
  }) : _client = client,
       _pushDeviceRepository = pushDeviceRepository;

  static const String _updatesTable = 'study_live_activity_updates';
  static const String _tokensTable = 'study_live_activity_tokens';

  final SupabaseClient? _client;
  final PushDeviceRepository? _pushDeviceRepository;

  SupabaseClient get _db => _client ?? Supabase.instance.client;

  Future<String?> _deviceId() async {
    if (_db.auth.currentUser == null) return null;
    return (_pushDeviceRepository ?? PushDeviceRepository()).deviceInstallId();
  }

  @override
  Future<void> replacePlan(
    String customId,
    List<StudyLiveActivityPlannedUpdate> updates,
  ) async {
    if (!AppClock.isSimulated) return;
    await _guard('replacePlan', () async {
      final deviceId = await _deviceId();
      if (deviceId == null) return;
      final activityId = liveActivitySystemId(customId, simulated: true);
      final rows = studyLiveActivityUpdateRows(
        deviceId: deviceId,
        activityId: activityId,
        updates: updates,
        offset: AppClock.offset,
        realNow: AppClock.realNow(),
      );

      await _db
          .from(_updatesTable)
          .delete()
          .eq('device_id', deviceId)
          .eq('activity_id', activityId);
      final userId = _db.auth.currentUser!.id;
      if (rows.isNotEmpty) {
        await _db
            .from(_updatesTable)
            .insert([for (final row in rows) {...row, 'user_id': userId}]);
      }
    });
  }

  @override
  Future<void> removePlan(String customId) async {
    await _guard('removePlan', () async {
      final deviceId = await _deviceId();
      if (deviceId == null) return;
      await _db
          .from(_updatesTable)
          .delete()
          .eq('device_id', deviceId)
          .eq(
            'activity_id',
            liveActivitySystemId(customId, simulated: true),
          );
    });
  }

  @override
  Future<void> saveToken(String systemActivityId, String token) async {
    if (!AppClock.isSimulated) return;
    if (!systemActivityId.startsWith(kStudyLiveActivityIdPrefix)) return;
    await _guard('saveToken', () async {
      final deviceId = await _deviceId();
      if (deviceId == null) return;
      await _db.from(_tokensTable).upsert({
        'user_id': _db.auth.currentUser!.id,
        'device_id': deviceId,
        'activity_id': systemActivityId,
        'token': token,
        'updated_at': AppClock.realNow().toUtc().toIso8601String(),
      }, onConflict: 'user_id,device_id,activity_id');
    });
  }

  @override
  Future<void> clearAll() async {
    await _guard('clearAll', () async {
      final deviceId = await _deviceId();
      if (deviceId == null) return;
      await _db.from(_updatesTable).delete().eq('device_id', deviceId);
      await _db.from(_tokensTable).delete().eq('device_id', deviceId);
    });
  }

  Future<void> _guard(String action, Future<void> Function() run) async {
    try {
      await run();
    } catch (e, st) {
      // Die Studie darf an einem Backend-Fehler nicht scheitern; die App
      // aktualisiert die Activity im Vordergrund weiterhin selbst.
      if (kDebugMode) debugPrint('[StudyLiveActivity] $action failed: $e\n$st');
    }
  }
}

/// Zeilen für `study_live_activity_updates`: Zeitpunkte in echter Zeit,
/// Inhalt wie für das System, nur künftige Updates.
List<Map<String, dynamic>> studyLiveActivityUpdateRows({
  required String deviceId,
  required String activityId,
  required List<StudyLiveActivityPlannedUpdate> updates,
  required Duration offset,
  required DateTime realNow,
}) {
  final rows = <Map<String, dynamic>>[];
  for (final update in updates) {
    final deliverAt = update.at.toUtc().subtract(offset);
    if (!deliverAt.isAfter(realNow.toUtc())) continue;
    rows.add({
      'device_id': deviceId,
      'activity_id': activityId,
      'event': update.ended ? 'end' : 'update',
      'content_state': studyLiveActivityPushContentState(
        update.payload,
        offset,
      ),
      'deliver_at': deliverAt.toIso8601String(),
    });
  }
  return rows;
}
