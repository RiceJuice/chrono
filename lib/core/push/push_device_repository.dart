import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// FCM-Token pro Gerät in [public.profile_push_devices] (mehrere Geräte pro User).
class PushDeviceRepository {
  PushDeviceRepository({
    SupabaseClient? client,
    SharedPreferences? prefs,
    @visibleForTesting String? platform,
  }) : _client = client ?? Supabase.instance.client,
       _prefs = prefs,
       _platformOverride = platform;

  static const String _deviceIdPrefsKey = 'push_device_install_id';

  /// Konto, dessen Zeile für dieses Gerät auf dem Server liegt. Leer heißt:
  /// keine Zeile. Fehlt der Wert, stammt die Installation von einer Version,
  /// die ihn noch nicht geführt hat.
  static const String registeredUserPrefsKey = 'push_registered_user_id';

  final SupabaseClient _client;
  final SharedPreferences? _prefs;
  final String? _platformOverride;

  Future<SharedPreferences> _preferences() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<String> _deviceInstallId() async {
    final prefs = await _preferences();
    final existing = prefs.getString(_deviceIdPrefsKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final id = _newInstallId();
    await prefs.setString(_deviceIdPrefsKey, id);
    return id;
  }

  static String _newInstallId() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
        '${hex(bytes[4])}${hex(bytes[5])}-'
        '${hex(bytes[6])}${hex(bytes[7])}-'
        '${hex(bytes[8])}${hex(bytes[9])}-'
        '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
  }

  String? _platformLabel() {
    if (_platformOverride != null) return _platformOverride;
    if (kIsWeb) return null;
    if (Platform.isIOS) return 'ios';
    if (Platform.isAndroid) return 'android';
    return null;
  }

  Future<String> deviceInstallId() => _deviceInstallId();

  Future<void> saveToken(String token) async {
    final userId = _client.auth.currentUser?.id;
    final platform = _platformLabel();
    if (userId == null || platform == null) return;

    final deviceId = await _deviceInstallId();
    final now = DateTime.now().toUtc().toIso8601String();

    await _client.from('profile_push_devices').upsert({
      'user_id': userId,
      'device_id': deviceId,
      'fcm_token': token,
      'platform': platform,
      'updated_at': now,
      // Diese Version meldet Tokens per Push gestarteter Live Activities
      // nativ zurück (AppDelegate), erst dann startet der Server sie per Push.
      if (platform == 'ios') 'live_activity_push_start': true,
    }, onConflict: 'user_id,device_id');
    await markRegistered(userId);

    // profiles.fcm_token nicht mehr befüllen (Legacy, nur profile_push_devices).
  }

  /// Nach jedem Schreiben eines FCM-Tokens aufrufen, damit die Zeile nach einer
  /// Abmeldung ohne Netz nicht vergessen wird. Ohne Token nicht aufrufen: Nur
  /// beim Schreiben des Tokens entfernt der Server die Zeile eines früheren
  /// Kontos, sonst ginge dessen Vormerkung verloren.
  Future<void> markRegistered(String userId) async {
    final prefs = await _preferences();
    await prefs.setString(registeredUserPrefsKey, userId);
  }

  Future<void> clearTokenForCurrentDevice() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final deviceId = await _deviceInstallId();
      await _client
          .from('profile_push_devices')
          .delete()
          .eq('user_id', userId)
          .eq('device_id', deviceId);
      final prefs = await _preferences();
      final registeredUserId = prefs.getString(registeredUserPrefsKey);
      if (registeredUserId == null || registeredUserId == userId) {
        await prefs.setString(registeredUserPrefsKey, '');
      }
    } catch (_) {
      // Abmeldung soll nicht scheitern. Die Zeile bleibt vorgemerkt, bis
      // [revokeOrphanedRegistration] den Token ungültig macht.
    }
  }

  /// Ob auf dem Server noch eine Zeile eines Kontos liegt, das hier nicht mehr
  /// angemeldet ist (Abmeldung ohne Netz, Sitzung abgelaufen oder widerrufen).
  Future<bool> hasOrphanedRegistration() async {
    final userId = _client.auth.currentUser?.id;
    final prefs = await _preferences();
    final registeredUserId = prefs.getString(registeredUserPrefsKey);
    if (registeredUserId == null) {
      return userId == null && prefs.containsKey(_deviceIdPrefsKey);
    }
    return registeredUserId.isNotEmpty && registeredUserId != userId;
  }

  /// Macht den Token über [deleteToken] ungültig, wenn die Zeile auf dem Server
  /// mangels Sitzung nicht mehr löschbar ist. FCM lehnt ihn dann ab, und der
  /// Server entfernt die Zeile beim nächsten Versand. Schlägt es fehl (kein
  /// Netz), bleibt die Zeile für den nächsten Versuch vorgemerkt.
  Future<void> revokeOrphanedRegistration(
    Future<void> Function() deleteToken,
  ) async {
    if (!await hasOrphanedRegistration()) return;
    try {
      await deleteToken();
      final prefs = await _preferences();
      await prefs.setString(registeredUserPrefsKey, '');
    } catch (e) {
      if (kDebugMode) debugPrint('[FCM] token revoke failed: $e');
    }
  }
}
