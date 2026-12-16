import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../firebase_options.dart';
import '../../features/login/presentation/providers/profile_gate_notifier.dart';
import '../network/connectivity_notifier.dart';
import 'push_notification_service.dart';

/// Startet FCM-Sync für eingeloggte Nutzer nach Login; stoppt beim Logout.
///
/// Konnte die Abmeldung den Token nicht vom Server löschen (kein Netz, Sitzung
/// abgelaufen), wird er ungültig gemacht, sobald wieder Netz da ist.
class PushNotificationBootstrap {
  PushNotificationBootstrap({
    required ProfileGateNotifier profileGate,
    required ConnectivityNotifier connectivity,
    PushNotificationService? pushService,
    SupabaseClient? supabase,
  }) : _profileGate = profileGate,
       _connectivity = connectivity,
       _pushService = pushService ?? PushNotificationService(),
       _supabase = supabase ?? Supabase.instance.client {
    _profileGate.addListener(_onProfileGateChanged);
    _connectivity.addListener(_onConnectivityChanged);
    _authSub = _supabase.auth.onAuthStateChange.listen(_onAuthStateChanged);
    _onProfileGateChanged();
    unawaited(_revokeIfNeeded());
  }

  final ProfileGateNotifier _profileGate;
  final ConnectivityNotifier _connectivity;
  final PushNotificationService _pushService;
  final SupabaseClient _supabase;
  StreamSubscription<AuthState>? _authSub;
  bool _syncInFlight = false;
  bool _revokeInFlight = false;

  static PushNotificationBootstrap? _instance;

  static void start({
    required ProfileGateNotifier profileGate,
    required ConnectivityNotifier connectivity,
  }) {
    if (!DefaultFirebaseOptions.isConfigured) {
      if (kDebugMode) {
        debugPrint(
          '[FCM] skipped: run flutterfire configure (see backend/PUSH_NOTIFICATIONS.md)',
        );
      }
      return;
    }
    if (!PushNotificationService.supportsPush) return;
    _instance?.dispose();
    _instance = PushNotificationBootstrap(
      profileGate: profileGate,
      connectivity: connectivity,
    );
  }

  static Future<void> disposeInstance() async {
    await _instance?.dispose();
    _instance = null;
  }

  void _onAuthStateChanged(AuthState state) {
    if (state.event == AuthChangeEvent.signedOut) {
      // Mit Netz hat das bewusste Abmelden die Zeile schon vorher gelöscht.
      // Hier ist die Sitzung weg, es bleibt nur das Widerrufen des Tokens.
      unawaited(_revokeIfNeeded());
    }
  }

  void _onConnectivityChanged() {
    if (!_connectivity.isOffline) unawaited(_revokeIfNeeded());
  }

  Future<void> _revokeIfNeeded() async {
    if (_revokeInFlight) return;
    _revokeInFlight = true;
    try {
      await _pushService.revokeOrphanedToken();
    } finally {
      _revokeInFlight = false;
    }
  }

  void _onProfileGateChanged() {
    if (!_profileGate.isReady) return;
    if (!_profileGate.data.hasSession) return;
    unawaited(_syncIfNeeded());
  }

  Future<void> _syncIfNeeded() async {
    if (_syncInFlight) return;
    if (_supabase.auth.currentSession == null) return;
    _syncInFlight = true;
    try {
      await _pushService.syncTokenForCurrentUser();
    } finally {
      _syncInFlight = false;
    }
  }

  Future<void> dispose() async {
    _profileGate.removeListener(_onProfileGateChanged);
    _connectivity.removeListener(_onConnectivityChanged);
    await _authSub?.cancel();
    _authSub = null;
  }
}
