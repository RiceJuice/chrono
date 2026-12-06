import '../../../../core/auth/profile_role_ids.dart';

/// Im Profil / Login-Entwurf verwendete Rollen-Bezeichner (Sprache der API).
///
/// UI-Logik soll diese Konstanten nutzen, damit später weitere Rollen
/// ergänzt werden können, ohne Magic Strings zu verstreuen.
class LoginFlowRoleIds {
  LoginFlowRoleIds._();

  static const String student = 'Schüler';
  static const String guardian = 'Elternteil';

  /// Rollen mit eigenem Musikunterricht (Stimmbildung, Instrumentalunterricht):
  /// Schüler und die versteckte Admin-Rolle.
  static bool hasMusicLessons(String? role) {
    final trimmed = role?.trim();
    return trimmed == student || trimmed == ProfileRoleIds.admin;
  }
}
