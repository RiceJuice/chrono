import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend_connector.dart';
import 'local_account_data.dart';
import 'powersync_config.dart';

/// Verbindet PowerSync mit dem Supabase-Auth-Lebenszyklus (Demo-Pattern) und
/// leert die lokalen Kontodaten beim Abmelden.
class PowerSyncAuthBinding {
  PowerSyncAuthBinding._();

  static StreamSubscription<AuthState>? _authSub;
  static BackendConnector? _connector;
  static bool _discardPendingOnSignOut = false;

  /// Reiht Verbinden und Leeren hintereinander: Sonst könnte das Leeren eines
  /// alten Kontos die Verbindung des neuen treffen.
  static Future<void> _queue = Future<void>.value();

  static const Duration _connectTimeout = Duration(seconds: 8);

  /// Vor einem bewussten Abmelden (oder Löschen des Kontos) aufrufen: Dann
  /// werden auch noch nicht hochgeladene Änderungen verworfen.
  static void discardPendingOnNextSignOut() => _discardPendingOnSignOut = true;

  /// Nimmt [discardPendingOnNextSignOut] zurück, wenn das Abmelden scheitert.
  static void keepPendingOnNextSignOut() => _discardPendingOnSignOut = false;

  static Future<void> start(PowerSyncDatabase db) async {
    await _authSub?.cancel();
    final client = Supabase.instance.client;
    final accountData = LocalAccountData(db);

    Future<void> connectIfNeeded() async {
      if (!isPowerSyncSyncEnabled()) return;
      if (client.auth.currentSession == null) return;
      if (db.connected) await db.disconnect();
      _connector = BackendConnector(supabase: client);
      await db.connect(connector: _connector!);
    }

    Future<void> claimAndConnect() async {
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;
      await accountData.claimFor(userId);
      await _connectSafely(connectIfNeeded);
    }

    _authSub = client.auth.onAuthStateChange.listen((data) {
      switch (data.event) {
        case AuthChangeEvent.signedIn:
          _discardPendingOnSignOut = false;
          unawaited(_enqueue(claimAndConnect));
        case AuthChangeEvent.signedOut:
          _connector = null;
          final discardPending = _discardPendingOnSignOut;
          _discardPendingOnSignOut = false;
          unawaited(
            _enqueue(
              () => accountData.releaseAfterSignOut(
                discardPending: discardPending,
              ),
            ),
          );
        case AuthChangeEvent.tokenRefreshed:
          _connector?.prefetchCredentials();
        default:
          break;
      }
    });

    // Ohne Session können Reste einer früheren Abmeldung liegen geblieben sein.
    await _enqueue(
      () => client.auth.currentSession == null
          ? accountData.releaseAfterSignOut(discardPending: false)
          : claimAndConnect(),
    );
  }

  static Future<void> _enqueue(Future<void> Function() step) {
    return _queue = _queue.then((_) => step()).catchError((
      Object error,
      StackTrace stack,
    ) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'PowerSyncAuthBinding',
        ),
      );
    });
  }

  static Future<void> _connectSafely(Future<void> Function() connect) async {
    try {
      await connect().timeout(_connectTimeout);
    } catch (_) {
      // Offline oder langsames Netz: Sync verbindet sich beim nächsten Versuch.
    }
  }

  static Future<void> dispose() async {
    await _authSub?.cancel();
    _authSub = null;
    _connector = null;
  }
}
