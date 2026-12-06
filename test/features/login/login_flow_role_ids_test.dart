import 'package:chronoapp/core/auth/profile_role_ids.dart';
import 'package:chronoapp/features/login/domain/models/login_flow_role_ids.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LoginFlowRoleIds.hasMusicLessons', () {
    test('gilt fuer Schueler und Admin', () {
      expect(LoginFlowRoleIds.hasMusicLessons(LoginFlowRoleIds.student), true);
      expect(LoginFlowRoleIds.hasMusicLessons(ProfileRoleIds.admin), true);
      expect(LoginFlowRoleIds.hasMusicLessons(' Admin '), true);
    });

    test('gilt nicht fuer Eltern oder fehlende Rolle', () {
      expect(
        LoginFlowRoleIds.hasMusicLessons(LoginFlowRoleIds.guardian),
        false,
      );
      expect(LoginFlowRoleIds.hasMusicLessons(null), false);
      expect(LoginFlowRoleIds.hasMusicLessons(''), false);
    });
  });
}
