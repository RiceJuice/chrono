import 'package:chronoapp/features/login/domain/models/guardian_child_link.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_active_child_id.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_child_removal.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_own_links.dart';
import 'package:flutter_test/flutter_test.dart';

const _linkA = GuardianChildLink(
  id: 'link-a',
  guardianId: 'guardian-1',
  childId: 'child-a',
  status: 'confirmed',
  childClassName: '8a',
  childFirstName: 'Anna',
);

const _linkB = GuardianChildLink(
  id: 'link-b',
  guardianId: 'guardian-1',
  childId: 'child-b',
  status: 'confirmed',
  childClassName: '10a',
);

const _linkC = GuardianChildLink(
  id: 'link-c',
  guardianId: 'guardian-1',
  childId: 'child-c',
  status: 'confirmed',
  childClassName: '5b',
);

void main() {
  group('activeChildAfterRemoval', () {
    test('laesst das aktive Kind, wenn ein anderes entfernt wird', () {
      final result = activeChildAfterRemoval(
        confirmed: const [_linkA, _linkB],
        removedChildId: 'child-a',
        activeChildId: 'child-b',
      );
      expect(result.needsChange, isFalse);
      expect(result.next, isNull);
    });

    test('waehlt ein verbleibendes Kind, wenn das aktive entfernt wird', () {
      final result = activeChildAfterRemoval(
        confirmed: const [_linkA, _linkB, _linkC],
        removedChildId: 'child-b',
        activeChildId: 'child-b',
      );
      expect(result.needsChange, isTrue);
      expect(result.next?.childId, 'child-a');
    });

    test('hebt die Auswahl auf, wenn kein Kind mehr bleibt', () {
      final result = activeChildAfterRemoval(
        confirmed: const [_linkA],
        removedChildId: 'child-a',
        activeChildId: 'child-a',
      );
      expect(result.needsChange, isTrue);
      expect(result.next, isNull);
    });

    test('setzt ein Kind, wenn vorher keines ausgewaehlt war', () {
      final result = activeChildAfterRemoval(
        confirmed: const [_linkA, _linkC],
        removedChildId: 'child-a',
        activeChildId: null,
      );
      expect(result.needsChange, isTrue);
      expect(result.next?.childId, 'child-c');
    });
  });

  group('visibleGuardianOwnLinks', () {
    test('blendet widerrufene Verknuepfungen aus', () {
      const revoked = GuardianChildLink(
        id: 'link-r',
        guardianId: 'guardian-1',
        childId: 'child-r',
        status: 'revoked',
      );
      const pending = GuardianChildLink(
        id: 'link-p',
        guardianId: 'guardian-1',
        childId: 'child-p',
        status: 'pending',
      );
      expect(visibleGuardianOwnLinks(const [_linkA, revoked, pending]), const [
        _linkA,
        pending,
      ]);
    });
  });

  group('guardianChildRemovalCopy', () {
    test('nutzt den Namen bei bestaetigten Kindern', () {
      final copy = guardianChildRemovalCopy(_linkA);
      expect(copy.title, 'Kind entfernen?');
      expect(copy.message, startsWith('Anna wird von deinem Konto entbunden.'));
    });

    test('formuliert offene Anfragen als Zurueckziehen', () {
      const pending = GuardianChildLink(
        id: 'link-p',
        guardianId: 'guardian-1',
        childId: 'child-p',
        status: 'pending',
      );
      final copy = guardianChildRemovalCopy(pending);
      expect(copy.title, 'Anfrage zurückziehen?');
      expect(copy.message, contains('an dieses Kind'));
    });
  });
}
