import 'package:chronoapp/features/login/domain/guardian_link_status.dart';
import 'package:chronoapp/features/login/domain/models/guardian_child_link.dart';
import 'package:flutter_test/flutter_test.dart';

GuardianChildLink _link(String status) {
  return GuardianChildLink(
    id: 'link-1',
    guardianId: 'guardian-1',
    childId: 'child-1',
    status: status,
    childFirstName: 'Max',
    childLastName: 'Muster',
  );
}

void main() {
  group('mergeGuardianChildLinks', () {
    test('bevorzugt bestätigt gegenüber ausstehend (lokal)', () {
      final merged = mergeGuardianChildLinks(
        _link(GuardianLinkStatus.confirmed),
        _link(GuardianLinkStatus.pending),
      );
      expect(merged.isConfirmed, isTrue);
    });

    test('bevorzugt bestätigt gegenüber ausstehend (remote)', () {
      final merged = mergeGuardianChildLinks(
        _link(GuardianLinkStatus.pending),
        _link(GuardianLinkStatus.confirmed),
      );
      expect(merged.isConfirmed, isTrue);
    });
  });

  group('mergeGuardianLinkCollections', () {
    test('übernimmt bestätigten Remote-Status trotz ausstehend lokal', () {
      final local = [_link(GuardianLinkStatus.pending)];
      final remote = [_link(GuardianLinkStatus.confirmed)];

      final merged = mergeGuardianLinkCollections(local, remote);

      expect(merged, hasLength(1));
      expect(merged.single.isConfirmed, isTrue);
    });

    test('behält lokale Links ohne Remote-Eintrag', () {
      final localOnly = GuardianChildLink(
        id: 'link-local',
        guardianId: 'guardian-1',
        childId: 'child-local',
        status: GuardianLinkStatus.pending,
      );
      final remote = [_link(GuardianLinkStatus.confirmed)];

      final merged = mergeGuardianLinkCollections([localOnly], remote);

      expect(merged, hasLength(2));
      expect(
        merged.where((link) => link.id == 'link-local').single.isPending,
        isTrue,
      );
    });
  });

  group('oneGuardianLinkPerChild', () {
    GuardianChildLink link(
      String id,
      String childId,
      String status, {
      DateTime? createdAt,
    }) => GuardianChildLink(
      id: id,
      guardianId: 'guardian-1',
      childId: childId,
      status: status,
      createdAt: createdAt,
    );

    test('bestaetigte Verknuepfung verdraengt alte offene Anfrage', () {
      final stalePending = link(
        'local-pending',
        'child-1',
        GuardianLinkStatus.pending,
        createdAt: DateTime.utc(2026, 12, 18),
      );
      final confirmed = link(
        'server-confirmed',
        'child-1',
        GuardianLinkStatus.confirmed,
        createdAt: DateTime.utc(2026, 12, 1),
      );
      final other = link('other', 'child-2', GuardianLinkStatus.pending);

      expect(oneGuardianLinkPerChild([stalePending, other, confirmed]), [
        other,
        confirmed,
      ]);
    });

    test('ohne Bestaetigung gewinnt die neuere Verknuepfung', () {
      final older = link(
        'older',
        'child-1',
        GuardianLinkStatus.rejected,
        createdAt: DateTime.utc(2026, 11, 1),
      );
      final newer = link(
        'newer',
        'child-1',
        GuardianLinkStatus.pending,
        createdAt: DateTime.utc(2026, 12, 1),
      );

      expect(oneGuardianLinkPerChild([older, newer]), [newer]);
      expect(oneGuardianLinkPerChild([newer, older]), [newer]);
    });

    test('verschiedene Kinder bleiben in ihrer Reihenfolge', () {
      final a = link('a', 'child-1', GuardianLinkStatus.confirmed);
      final b = link('b', 'child-2', GuardianLinkStatus.pending);
      expect(oneGuardianLinkPerChild([a, b]), [a, b]);
    });
  });

  group('guardianSearchLinkedLabel', () {
    test('markiert verbundene und angefragte Kinder', () {
      expect(
        guardianSearchLinkedLabel(_link(GuardianLinkStatus.confirmed)),
        'Verbunden',
      );
      expect(
        guardianSearchLinkedLabel(_link(GuardianLinkStatus.pending)),
        'Angefragt',
      );
    });

    test('erlaubt neue Anfrage ohne Verknuepfung oder nach Ablehnung', () {
      expect(guardianSearchLinkedLabel(null), isNull);
      expect(
        guardianSearchLinkedLabel(_link(GuardianLinkStatus.rejected)),
        isNull,
      );
    });
  });
}
