import 'package:chronoapp/features/login/presentation/pages/guardian_pending/guardian_pending_status_list.dart';
import 'package:chronoapp/features/login/domain/models/guardian_child_link.dart';
import 'package:chronoapp/core/theme/app_color_schemes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('pendingLinkStatus', () {
    test('mappt Link-Status auf Anzeige-Status', () {
      const pending = GuardianChildLink(
        id: '1',
        guardianId: 'g',
        childId: 'c',
        status: GuardianLinkStatus.pending,
      );
      const confirmed = GuardianChildLink(
        id: '2',
        guardianId: 'g',
        childId: 'c',
        status: GuardianLinkStatus.confirmed,
      );
      const rejected = GuardianChildLink(
        id: '3',
        guardianId: 'g',
        childId: 'c',
        status: GuardianLinkStatus.rejected,
      );

      expect(pendingLinkStatus(pending), GuardianPendingLinkStatus.waiting);
      expect(pendingLinkStatus(confirmed), GuardianPendingLinkStatus.confirmed);
      expect(pendingLinkStatus(rejected), GuardianPendingLinkStatus.rejected);
    });
  });

  group('pendingLinkChipColors', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final entry in {
      'Dark Mode': AppColorSchemes.darkScheme(),
      'Light Mode': AppColorSchemes.lightScheme(),
    }.entries) {
      test('Bestaetigt ist im ${entry.key} lesbar', () {
        final scheme = entry.value;
        final colors = pendingLinkChipColors(
          scheme,
          GuardianPendingLinkStatus.confirmed,
        );
        final card = Color.alphaBlend(
          scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          scheme.surface,
        );
        final chip = Color.alphaBlend(colors.background, card);
        expect(contrast(colors.foreground, chip), greaterThanOrEqualTo(4.5));
      });
    }
  });
}
