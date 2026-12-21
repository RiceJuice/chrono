import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/profile_role_ids.dart';
import '../../../core/database/powersync_schema.dart';
import '../domain/models/guardian_child_link.dart';
import '../domain/models/guardian_child_share_permissions.dart';
import '../domain/models/login_flow_role_ids.dart';

class GuardianLinkRepositoryException implements Exception {
  GuardianLinkRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Ergebnis einer direkten Server-Prüfung einer Verknüpfungsanfrage.
enum GuardianLinkRemoteState {
  /// Die Anfrage existiert auf dem Server und ist noch offen.
  pending,

  /// Die Anfrage existiert auf dem Server nicht (mehr) oder ist beantwortet.
  gone,

  /// Server nicht erreichbar oder Fehler – Zustand unbekannt.
  unknown,
}

class NotifyLinkResult {
  const NotifyLinkResult({
    required this.pushDelivered,
    this.sent = 0,
    this.failed = 0,
  });

  final bool pushDelivered;
  final int sent;
  final int failed;
}

class RequestLinksResult {
  const RequestLinksResult({
    required this.createdLinks,
    required this.skippedChildIds,
    required this.anyPushFailed,
  });

  final List<GuardianChildLink> createdLinks;
  final List<String> skippedChildIds;
  final bool anyPushFailed;

  bool get hasCreatedLinks => createdLinks.isNotEmpty;
}

class GuardianLinkRequestResult {
  const GuardianLinkRequestResult({
    required this.link,
    required this.notifyResult,
  });

  final GuardianChildLink link;
  final NotifyLinkResult notifyResult;
}

class GuardianLinkRepository {
  GuardianLinkRepository(this._db, {SupabaseClient? supabase})
    : _supabase = supabase ?? Supabase.instance.client;

  final PowerSyncDatabase? _db;
  final SupabaseClient _supabase;

  static const _linkSelectColumns =
      'id, guardian_id, child_id, status, created_at, responded_at, '
      'reminder_sent_at, child_share_permissions';

  String? get _userId => _supabase.auth.currentUser?.id;

  Future<List<StudentSearchResult>> searchStudents(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];

    if (_userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    try {
      await _ensureCallerIsGuardian();
      return await _searchViaRpc(trimmed);
    } on PostgrestException catch (e) {
      if (kDebugMode) {
        debugPrint(
          'search_students_for_guardian RPC fehlgeschlagen: ${e.message}',
        );
      }
      throw GuardianLinkRepositoryException(_mapSearchError(e));
    } on GuardianLinkRepositoryException {
      rethrow;
    } catch (e) {
      throw GuardianLinkRepositoryException(
        'Schüler-Suche fehlgeschlagen. Bitte erneut versuchen.',
      );
    }
  }

  Future<List<StudentSearchResult>> _searchViaRpc(String query) async {
    final rows = await _supabase.rpc(
      'search_students_for_guardian',
      params: {'p_query': query},
    );
    return _parseStudentRows(rows);
  }

  List<StudentSearchResult> _parseStudentRows(Object? rows) {
    if (rows == null) return const [];

    final rawList = rows is List
        ? rows
        : rows is Map
        ? [rows]
        : const [];

    final results = <StudentSearchResult>[];
    for (final row in rawList) {
      if (row is! Map) continue;
      final parsed = StudentSearchResult.fromJson(
        Map<String, dynamic>.from(row),
      );
      if (parsed.id.isNotEmpty) results.add(parsed);
    }
    return results;
  }

  Future<void> _ensureCallerIsGuardian() async {
    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    final row = await _supabase
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();
    final role = row?['role']?.toString().trim();
    if (role == LoginFlowRoleIds.guardian || role == ProfileRoleIds.admin) {
      return;
    }

    final updated = await _supabase
        .from('profiles')
        .update({'role': LoginFlowRoleIds.guardian})
        .eq('id', userId)
        .select('role')
        .maybeSingle();
    final afterRole = updated?['role']?.toString().trim();
    if (afterRole != LoginFlowRoleIds.guardian &&
        afterRole != ProfileRoleIds.admin) {
      throw GuardianLinkRepositoryException(
        'Rolle konnte nicht gespeichert werden. Bitte erneut versuchen.',
      );
    }
  }

  String _mapSearchError(PostgrestException e) {
    final message = e.message.toLowerCase();
    if (message.contains('infinite recursion') ||
        message.contains('recursion')) {
      return 'Profil-Zugriff fehlgeschlagen. Bitte App neu starten und erneut versuchen.';
    }
    if (message.contains('elternteil') ||
        message.contains('forbidden') ||
        e.code == '42501') {
      return 'Nur Elternteile können nach Schülern suchen. Bitte Rolle prüfen.';
    }
    if (message.contains('not authenticated')) {
      return 'Bitte melde dich erneut an.';
    }
    return 'Schüler-Suche fehlgeschlagen: ${e.message}';
  }

  /// Sendet eine Anfrage an ein Kind. Laeuft ueber dieselbe RPC wie
  /// [requestLinks], damit abgelehnte oder widerrufene Verknuepfungen
  /// erneut angefragt werden koennen.
  Future<GuardianLinkRequestResult> requestLink(String childId) async {
    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    try {
      final rows = await _supabase.rpc(
        'request_guardian_links',
        params: {
          'p_child_ids': [childId],
        },
      );

      final rawList = rows is List ? rows : const [];
      for (final row in rawList) {
        if (row is! Map) continue;
        final data = Map<String, dynamic>.from(row);
        if (data['was_inserted'] != true) {
          throw GuardianLinkRepositoryException(
            'Anfrage an dieses Kind wurde bereits gesendet.',
          );
        }
        final link = GuardianChildLink.fromRow(data);
        await _upsertLinkLocally(link);
        final notifyResult = await _notifyLinkAction(link.id, 'request');
        return GuardianLinkRequestResult(
          link: link,
          notifyResult: notifyResult,
        );
      }

      throw GuardianLinkRepositoryException(
        'Verknüpfungsanfrage fehlgeschlagen. Bitte erneut versuchen.',
      );
    } on GuardianLinkRepositoryException {
      rethrow;
    } catch (e) {
      throw GuardianLinkRepositoryException(
        'Verknüpfungsanfrage fehlgeschlagen. Bitte erneut versuchen.',
      );
    }
  }

  Future<RequestLinksResult> requestLinks(List<String> childIds) async {
    if (childIds.isEmpty) {
      throw GuardianLinkRepositoryException(
        'Bitte mindestens ein Kind auswählen.',
      );
    }

    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    try {
      final rows = await _supabase.rpc(
        'request_guardian_links',
        params: {'p_child_ids': childIds},
      );

      final createdLinks = <GuardianChildLink>[];
      final skippedChildIds = <String>[];
      final seenChildIds = <String>{};

      final rawList = rows is List ? rows : const [];
      for (final row in rawList) {
        if (row is! Map) continue;
        final data = Map<String, dynamic>.from(row);
        final link = GuardianChildLink.fromRow(data);
        seenChildIds.add(link.childId);
        final wasInserted = data['was_inserted'] == true;
        if (wasInserted) {
          createdLinks.add(link);
          await _upsertLinkLocally(link);
        } else {
          skippedChildIds.add(link.childId);
        }
      }

      for (final childId in childIds) {
        if (!seenChildIds.contains(childId)) {
          skippedChildIds.add(childId);
        }
      }

      var anyPushFailed = false;
      if (createdLinks.isNotEmpty) {
        final notifyResults = await Future.wait(
          createdLinks.map((link) => _notifyLinkAction(link.id, 'request')),
        );
        anyPushFailed = notifyResults.any((result) => !result.pushDelivered);
      }

      if (createdLinks.isEmpty && skippedChildIds.length == childIds.length) {
        throw GuardianLinkRepositoryException(
          'Anfragen an alle ausgewählten Kinder wurden bereits gesendet.',
        );
      }

      return RequestLinksResult(
        createdLinks: createdLinks,
        skippedChildIds: skippedChildIds.toList(growable: false),
        anyPushFailed: anyPushFailed,
      );
    } on PostgrestException {
      throw GuardianLinkRepositoryException(
        'Verknüpfungsanfrage fehlgeschlagen. Bitte erneut versuchen.',
      );
    } on GuardianLinkRepositoryException {
      rethrow;
    } catch (e) {
      throw GuardianLinkRepositoryException(
        'Verknüpfungsanfrage fehlgeschlagen. Bitte erneut versuchen.',
      );
    }
  }

  Future<void> respondToLink({
    required String linkId,
    required bool accept,
    GuardianChildSharePermissions sharePermissions =
        GuardianChildSharePermissions.minimal,
  }) async {
    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    final status = accept
        ? GuardianLinkStatus.confirmed
        : GuardianLinkStatus.rejected;

    try {
      final updated = await _supabase
          .from('guardian_child_links')
          .update({
            'status': status,
            'responded_at': DateTime.now().toUtc().toIso8601String(),
            if (accept) 'child_share_permissions': sharePermissions.toJson(),
          })
          .eq('id', linkId)
          .eq('child_id', userId)
          .eq('status', GuardianLinkStatus.pending)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw GuardianLinkRepositoryException(
          'Antwort konnte nicht gespeichert werden.',
        );
      }

      await _patchLinkStatusLocally(
        linkId: linkId,
        status: status,
        respondedAt: DateTime.now().toUtc(),
        sharePermissions: accept ? sharePermissions : null,
      );

      if (accept) {
        unawaited(_notifyLinkAction(linkId, 'confirmed'));
      } else {
        unawaited(_notifyLinkAction(linkId, 'rejected'));
      }
    } on GuardianLinkRepositoryException {
      rethrow;
    } catch (_) {
      throw GuardianLinkRepositoryException(
        'Antwort konnte nicht gespeichert werden.',
      );
    }
  }

  Future<void> updateSharePermissions({
    required String linkId,
    required GuardianChildSharePermissions sharePermissions,
  }) async {
    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    try {
      final updated = await _supabase
          .from('guardian_child_links')
          .update({'child_share_permissions': sharePermissions.toJson()})
          .eq('id', linkId)
          .eq('child_id', userId)
          .eq('status', GuardianLinkStatus.confirmed)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw GuardianLinkRepositoryException(
          'Freigaben konnten nicht gespeichert werden.',
        );
      }
    } on GuardianLinkRepositoryException {
      rethrow;
    } catch (_) {
      throw GuardianLinkRepositoryException(
        'Freigaben konnten nicht gespeichert werden.',
      );
    }
  }

  Future<void> sendReminder(String linkId) async {
    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    final link = await _fetchLinkRemote(linkId);
    if (link == null || link.guardianId != userId) {
      throw GuardianLinkRepositoryException('Anfrage nicht gefunden.');
    }
    if (!link.isPending) {
      throw GuardianLinkRepositoryException(
        'Erinnerung nur für ausstehende Anfragen möglich.',
      );
    }

    if (link.reminderSentAt != null) {
      final elapsed = DateTime.now().difference(link.reminderSentAt!);
      if (elapsed.inHours < 24) {
        throw GuardianLinkRepositoryException(
          'Erinnerung kann erst nach 24 Stunden erneut gesendet werden.',
        );
      }
    }

    await _notifyLinkAction(linkId, 'reminder');
  }

  /// Entbindet ein Kind vom Konto des Elternteils.
  ///
  /// Setzt die Verknuepfung auf `revoked` (bestaetigt, offen oder abgelehnt).
  /// Danach sieht der Elternteil keine Daten des Kindes mehr; eine neue
  /// Anfrage bleibt ueber [requestLink] moeglich.
  Future<void> revokeLink(String linkId) async {
    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    final now = DateTime.now().toUtc();
    try {
      final updated = await _supabase
          .from('guardian_child_links')
          .update({
            'status': GuardianLinkStatus.revoked,
            'responded_at': now.toIso8601String(),
          })
          .eq('id', linkId)
          .eq('guardian_id', userId)
          .neq('status', GuardianLinkStatus.revoked)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        final remote = await _fetchLinkRemote(linkId);
        if (remote == null || !remote.isRevoked) {
          throw GuardianLinkRepositoryException(
            'Kind konnte nicht entfernt werden.',
          );
        }
      }

      await _patchLinkStatusLocally(
        linkId: linkId,
        status: GuardianLinkStatus.revoked,
        respondedAt: now,
      );
    } on GuardianLinkRepositoryException {
      rethrow;
    } catch (_) {
      throw GuardianLinkRepositoryException(
        'Kind konnte nicht entfernt werden. Bitte erneut versuchen.',
      );
    }
  }

  /// Setzt das aktive Kind; `null` hebt die Auswahl auf.
  Future<void> setActiveChild(String? childId) async {
    final userId = _userId;
    if (userId == null) {
      throw GuardianLinkRepositoryException('Nicht angemeldet.');
    }

    try {
      await _supabase
          .from('profiles')
          .update({'active_child_id': childId})
          .eq('id', userId);
    } catch (_) {
      throw GuardianLinkRepositoryException(
        'Aktives Kind konnte nicht gespeichert werden.',
      );
    }
  }

  Stream<List<GuardianChildLink>> watchLinksForUser(String userId) {
    final db = _db;
    if (db == null) {
      return Stream.fromFuture(_loadLinksRemote(userId));
    }

    final controller = StreamController<List<GuardianChildLink>>.broadcast();
    StreamSubscription<dynamic>? sub;

    Future<void> emit() async {
      if (controller.isClosed) return;
      try {
        final links = await _loadLinksLocal(userId);
        if (!controller.isClosed) controller.add(links);
      } catch (_) {
        if (!controller.isClosed) controller.add(const []);
      }
    }

    controller.onListen = () async {
      await emit();
      sub = db
          .watch(
            '''
            SELECT id FROM $kGuardianChildLinksTable
            WHERE guardian_id = ? OR child_id = ?
            ''',
            parameters: [userId, userId],
          )
          .listen((_) => unawaited(emit()));
    };

    controller.onCancel = () async {
      await sub?.cancel();
      sub = null;
    };

    return controller.stream;
  }

  Stream<List<GuardianChildLink>> watchPendingForChild(String childId) {
    return watchLinksForUser(
      childId,
    ).map((links) => links.where((l) => l.isPending).toList(growable: false));
  }

  Future<List<GuardianChildLink>> loadPendingLinksForChild(
    String childId,
  ) async {
    final links = await _loadLinksLocal(childId);
    return pendingLinksForChild(links, childId);
  }

  /// Filtert aus einer Link-Liste die ausstehenden Anfragen für ein Kind.
  @visibleForTesting
  static List<GuardianChildLink> pendingLinksForChild(
    List<GuardianChildLink> links,
    String childId,
  ) {
    return links
        .where((link) => link.childId == childId && link.isPending)
        .toList(growable: false);
  }

  Future<List<GuardianChildLink>> loadLinksRemote(String userId) =>
      _loadLinksRemote(userId);

  Future<GuardianLinkSummary> loadSummaryForGuardian(String guardianId) async {
    final localLinks = await _loadLinksLocal(guardianId);
    final own = localLinks
        .where((link) => link.guardianId == guardianId)
        .toList(growable: false);

    return GuardianLinkSummary(
      confirmedLinks: own
          .where((link) => link.isConfirmed)
          .toList(growable: false),
      pendingLinks: own.where((link) => link.isPending).toList(growable: false),
    );
  }

  Future<GuardianChildLink?> fetchLinkById(String linkId) async {
    return await _fetchLinkRemote(linkId) ?? await _fetchLinkLocal(linkId);
  }

  /// Prüft direkt am Server, ob eine Anfrage noch offen ist.
  ///
  /// Lokal (PowerSync) können verwaiste Pending-Einträge liegen, die auf dem
  /// Server längst gelöscht oder beantwortet sind. Diese dürfen keinen
  /// Bestätigungsdialog mehr auslösen.
  Future<GuardianLinkRemoteState> checkLinkRemoteState(String linkId) async {
    try {
      final row = await _supabase
          .from('guardian_child_links')
          .select('id, status')
          .eq('id', linkId)
          .maybeSingle();
      return remoteStateForRow(
        row == null ? null : Map<String, dynamic>.from(row),
      );
    } catch (_) {
      return GuardianLinkRemoteState.unknown;
    }
  }

  /// Leitet aus einer Serverzeile (oder deren Fehlen) den Anfragezustand ab.
  @visibleForTesting
  static GuardianLinkRemoteState remoteStateForRow(Map<String, dynamic>? row) {
    if (row == null) return GuardianLinkRemoteState.gone;
    return row['status'] == GuardianLinkStatus.pending
        ? GuardianLinkRemoteState.pending
        : GuardianLinkRemoteState.gone;
  }

  Future<NotifyLinkResult> _notifyLinkAction(
    String linkId,
    String action,
  ) async {
    try {
      final response = await _supabase.functions.invoke(
        'notify-guardian-link',
        body: {'link_id': linkId, 'action': action},
      );

      final data = response.data;
      if (data is Map) {
        final sent = _parseInt(data['sent']);
        final failed = _parseInt(data['failed']);
        return NotifyLinkResult(
          pushDelivered: sent > 0,
          sent: sent,
          failed: failed,
        );
      }

      return const NotifyLinkResult(pushDelivered: true);
    } catch (_) {
      return const NotifyLinkResult(pushDelivered: false);
    }
  }

  int _parseInt(Object? value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<GuardianChildLink?> _fetchLinkRemote(String linkId) async {
    try {
      final row = await _supabase
          .from('guardian_child_links')
          .select(_linkSelectColumns)
          .eq('id', linkId)
          .maybeSingle();
      if (row == null) return null;
      return GuardianChildLink.fromRow(Map<String, dynamic>.from(row));
    } catch (_) {
      return null;
    }
  }

  Future<GuardianChildLink?> _fetchLinkLocal(String linkId) async {
    final db = _db;
    if (db == null) return _fetchLinkRemote(linkId);
    try {
      final rows = await db.getAll(
        '''
        SELECT id, guardian_id, child_id, status, created_at, responded_at,
               reminder_sent_at, child_share_permissions
        FROM $kGuardianChildLinksTable
        WHERE id = ?
        LIMIT 1
        ''',
        [linkId],
      );
      if (rows.isEmpty) return null;
      return GuardianChildLink.fromRow(Map<String, dynamic>.from(rows.first));
    } catch (_) {
      return null;
    }
  }

  Future<List<GuardianChildLink>> _loadLinksRemote(String userId) async {
    try {
      final rows = await _supabase
          .from('guardian_child_links')
          .select(_linkSelectColumns)
          .or('guardian_id.eq.$userId,child_id.eq.$userId')
          .order('created_at', ascending: false);
      return (rows as List)
          .map(
            (row) => GuardianChildLink.fromRow(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<List<GuardianChildLink>> _loadLinksLocal(String userId) async {
    final db = _db;
    if (db == null) return _loadLinksRemote(userId);
    try {
      final rows = await db.getAll(
        '''
        SELECT
          gcl.id,
          gcl.guardian_id,
          gcl.child_id,
          gcl.status,
          gcl.created_at,
          gcl.responded_at,
          gcl.reminder_sent_at,
          gcl.child_share_permissions,
          cp.first_name AS child_first_name,
          cp.last_name AS child_last_name,
          cp.class_name AS child_class_name,
          cp.choir AS child_choir,
          cp.voice AS child_voice,
          cp.schooltrack AS child_schooltrack,
          cp.diet AS child_diet,
          gp.first_name AS guardian_first_name,
          gp.last_name AS guardian_last_name
        FROM $kGuardianChildLinksTable gcl
        LEFT JOIN $kProfilesTable cp ON cp.id = gcl.child_id
        LEFT JOIN $kProfilesTable gp ON gp.id = gcl.guardian_id
        WHERE gcl.guardian_id = ? OR gcl.child_id = ?
        ORDER BY gcl.created_at DESC
        ''',
        [userId, userId],
      );
      return rows
          .map(
            (row) => GuardianChildLink.fromRow(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _upsertLinkLocally(GuardianChildLink link) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.execute(
        '''
        INSERT INTO $kGuardianChildLinksTable
          (id, guardian_id, child_id, status, created_at, responded_at,
           reminder_sent_at, child_share_permissions)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          status = excluded.status,
          created_at = COALESCE(excluded.created_at, created_at),
          responded_at = excluded.responded_at,
          reminder_sent_at = excluded.reminder_sent_at,
          child_share_permissions = excluded.child_share_permissions
        ''',
        [
          link.id,
          link.guardianId,
          link.childId,
          link.status,
          link.createdAt?.toUtc().toIso8601String(),
          link.respondedAt?.toUtc().toIso8601String(),
          link.reminderSentAt?.toUtc().toIso8601String(),
          jsonEncode(link.sharePermissions.toJson()),
        ],
      );
    } catch (_) {
      // PowerSync-Sync holt den Eintrag nach — UI bleibt über Stream konsistent.
    }
  }

  Future<void> _patchLinkStatusLocally({
    required String linkId,
    required String status,
    required DateTime respondedAt,
    GuardianChildSharePermissions? sharePermissions,
  }) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.execute(
        '''
        UPDATE $kGuardianChildLinksTable
        SET status = ?, responded_at = ?,
            child_share_permissions = COALESCE(?, child_share_permissions)
        WHERE id = ?
        ''',
        [
          status,
          respondedAt.toUtc().toIso8601String(),
          sharePermissions != null
              ? jsonEncode(sharePermissions.toJson())
              : null,
          linkId,
        ],
      );
    } catch (_) {
      // Best effort — Server-Update war erfolgreich.
    }
  }
}

class GuardianLinkSummary {
  const GuardianLinkSummary({
    required this.confirmedLinks,
    required this.pendingLinks,
  });

  final List<GuardianChildLink> confirmedLinks;
  final List<GuardianChildLink> pendingLinks;

  bool get hasConfirmedLink => confirmedLinks.isNotEmpty;
  bool get hasPendingLink => pendingLinks.isNotEmpty;
  bool get hasAnyLink => confirmedLinks.isNotEmpty || pendingLinks.isNotEmpty;
}
