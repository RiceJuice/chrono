import 'package:flutter/foundation.dart';
import 'package:powersync/powersync.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/calendar/data/calendar_image_cache_manager.dart';
import '../../features/calendar/data/calendar_image_file_cache.dart';
import '../../features/calendar/data/calendar_signed_url_cache.dart';
import '../../features/homework/data/homework_local_repository.dart';
import '../../features/music_lessons/data/music_lessons_repository.dart';
import '../../features/settings/data/profile_avatar_photo_store.dart';
import 'school_subject_choices_cache.dart';

/// Kontobezogene Daten auf diesem Gerät: lokale Datenbank samt
/// Upload-Warteschlange, Profil-Kopien in den Preferences und Datei-Caches.
///
/// Merkt sich, welchem Konto die lokale Datenbank gehört. So werden Reste auch
/// dann entfernt, wenn die App beim Abmelden beendet wurde, bevor das Leeren
/// abgeschlossen war.
class LocalAccountData {
  LocalAccountData(this._db, {Future<void> Function()? clearFileCaches})
    : _clearFileCaches = clearFileCaches ?? clearAccountFileCaches;

  static const ownerPreferenceKey = 'local_data_owner_user_id';

  /// Geräteeinstellungen (Design, Farben) und die nur lokal vorhandenen
  /// Hausaufgaben-Markierungen (reine IDs) bleiben bewusst erhalten.
  static final List<String> _accountPreferencePrefixes = [
    HomeworkLocalRepository.storageKeyForProfile(''),
    SchoolSubjectChoicesCache.keyPrefix,
    MusicLessonsRepository.cacheKeyPrefix,
  ];

  final PowerSyncDatabase _db;
  final Future<void> Function() _clearFileCaches;

  /// Vor dem Verbinden aufrufen: entfernt Daten eines anderen Kontos, damit sie
  /// weder angezeigt noch unter dem neuen Konto hochgeladen werden.
  Future<void> claimFor(String userId) async {
    final preferences = await SharedPreferences.getInstance();
    final owner = preferences.getString(ownerPreferenceKey);
    if (owner == userId) return;
    if (owner != null) await _clear(preferences);
    await preferences.setString(ownerPreferenceKey, userId);
  }

  /// Nach dem Abmelden aufrufen. Ohne [discardPending] (Sitzung abgelaufen oder
  /// widerrufen) bleiben noch nicht hochgeladene Änderungen liegen, bis sich
  /// dasselbe Konto wieder anmeldet; [claimFor] verwirft sie bei einem anderen.
  Future<void> releaseAfterSignOut({required bool discardPending}) async {
    final preferences = await SharedPreferences.getInstance();
    await _db.disconnect();
    if (!discardPending &&
        preferences.getString(ownerPreferenceKey) != null &&
        await hasPendingUploads(_db)) {
      await _clearCaches(preferences);
      return;
    }
    await _clear(preferences);
  }

  static Future<bool> hasPendingUploads(PowerSyncDatabase db) async =>
      (await db.getUploadQueueStats()).count > 0;

  Future<void> _clear(SharedPreferences preferences) async {
    await _db.disconnectAndClear();
    await _clearCaches(preferences);
    // Erst nach Erfolg: sonst versucht der nächste Start es erneut.
    await preferences.remove(ownerPreferenceKey);
  }

  Future<void> _clearCaches(SharedPreferences preferences) async {
    final keys = preferences.getKeys().where(
      (key) => _accountPreferencePrefixes.any(key.startsWith),
    );
    for (final key in keys.toList(growable: false)) {
      await preferences.remove(key);
    }
    await _clearFileCaches();
  }
}

/// Entfernt heruntergeladene Bilder und signierte URLs.
Future<void> clearAccountFileCaches() async {
  for (final clear in <Future<void> Function()>[
    CalendarSignedUrlCache.shared.clear,
    CalendarImageFileCache.clear,
    CalendarImageCacheManager.instance.emptyCache,
    CacheManagerProfileAvatarPhotoStore().clear,
  ]) {
    try {
      await clear();
    } catch (e) {
      // Ein defekter Cache darf das Leeren der übrigen Daten nicht verhindern.
      if (kDebugMode) debugPrint('[LocalAccountData] cache clear failed: $e');
    }
  }
}
