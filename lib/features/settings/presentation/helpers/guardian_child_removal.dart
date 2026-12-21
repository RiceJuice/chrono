import 'dart:async';

import 'package:chronoapp/core/auth/auth_user_id_provider.dart';
import 'package:chronoapp/core/widgets/app_dialog.dart';
import 'package:chronoapp/features/login/domain/models/guardian_child_link.dart';
import 'package:chronoapp/features/login/presentation/providers/guardian_link_providers.dart';
import 'package:chronoapp/features/login/presentation/providers/profile_gate_provider.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_active_child_id.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_active_child_switch.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Texte des Bestaetigungsdialogs je nach Status der Verknuepfung.
({String title, String message, String confirmLabel}) guardianChildRemovalCopy(
  GuardianChildLink link,
) {
  final hasName = [
    link.childFirstName,
    link.childLastName,
  ].any((part) => part != null && part.trim().isNotEmpty);
  final name = hasName ? link.childDisplayName : 'dieses Kind';
  final subject = hasName ? link.childDisplayName : 'Das Kind';
  if (link.isPending) {
    return (
      title: 'Anfrage zurückziehen?',
      message:
          'Die Anfrage an $name wird zurückgezogen. '
          'Du kannst später eine neue Anfrage senden.',
      confirmLabel: 'Zurückziehen',
    );
  }
  if (link.isConfirmed) {
    return (
      title: 'Kind entfernen?',
      message:
          '$subject wird von deinem Konto entbunden. Du siehst danach weder '
          'Kalender noch Hausaufgaben dieses Kindes. Du kannst das Kind später '
          'erneut hinzufügen; es muss die Anfrage dann wieder bestätigen.',
      confirmLabel: 'Entfernen',
    );
  }
  return (
    title: 'Eintrag entfernen?',
    message: '$subject wird aus deiner Liste entfernt.',
    confirmLabel: 'Entfernen',
  );
}

/// Fragt nach und entbindet das Kind. Gibt `true` zurueck, wenn entfernt.
///
/// Fehler werden als [GuardianLinkRepositoryException] weitergereicht.
Future<bool> confirmAndRemoveGuardianChild(
  BuildContext context,
  WidgetRef ref,
  GuardianChildLink link,
) async {
  final copy = guardianChildRemovalCopy(link);
  final proceed = await showAppConfirmDialog(
    context: context,
    title: copy.title,
    message: copy.message,
    confirmLabel: copy.confirmLabel,
    confirmRole: AppDialogActionRole.destructive,
  );
  if (!proceed) return false;
  unawaited(HapticFeedback.heavyImpact());

  await removeGuardianChild(ref, link);
  return true;
}

/// Entbindet das Kind und waehlt bei Bedarf ein anderes aktives Kind.
Future<void> removeGuardianChild(WidgetRef ref, GuardianChildLink link) async {
  final repository = ref.read(guardianLinkRepositoryProvider);
  final userId = ref.read(authUserIdProvider).value;
  final links = ref.read(guardianLinksProvider).asData?.value ?? const [];
  final activeChildId = ref.read(profileGateDataProvider).activeChildId;

  await repository.revokeLink(link.id);

  if (userId == null || !link.isConfirmed) return;

  final change = activeChildAfterRemoval(
    confirmed: confirmedGuardianOwnLinks(links: links, guardianId: userId),
    removedChildId: link.childId,
    activeChildId: activeChildId,
  );
  if (!change.needsChange) return;

  final next = change.next;
  if (next != null) {
    await activateGuardianChildAndSyncFilters(ref, activeChild: next);
  } else {
    await repository.setActiveChild(null);
    await ref.read(profileGateProvider).refresh();
  }
}
