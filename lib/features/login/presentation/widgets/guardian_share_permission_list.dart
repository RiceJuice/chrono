import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/app_hairline_divider.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart'
    show CNSwitch;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../domain/models/guardian_child_share_permissions.dart';

/// Akzentfarbe der App fuer native Bedienelemente (Schalter, Buttons).
///
/// Im hellen Modus ist [ColorScheme.primary] (#CBBBA0) zu kontrastarm,
/// daher wird dort [ColorScheme.secondary] verwendet.
Color guardianShareTint(BuildContext context) {
  final theme = Theme.of(context);
  return theme.brightness == Brightness.dark
      ? theme.colorScheme.primary
      : theme.colorScheme.secondary;
}

/// Kurzbeschreibung einer Freigabe-Option.
String guardianSharePermissionSubtitle(String key) {
  return switch (key) {
    GuardianChildSharePermissions.schoolKey =>
      'Unterricht und schulische Termine',
    GuardianChildSharePermissions.mealKey => 'Mensa und Essensplan',
    GuardianChildSharePermissions.choirKey => 'Proben und Auftritte',
    GuardianChildSharePermissions.homeworkKey => 'Deine Aufgabenliste',
    _ => '',
  };
}

/// Text fuer den Abschnittsfuss: wer sieht was.
String guardianShareSummary({
  required String guardianName,
  required GuardianChildSharePermissions permissions,
}) {
  final enabled = guardianSharePermissionOptions
      .where((option) => permissions.isEnabled(option.key))
      .map((option) => option.label)
      .toList(growable: false);
  if (enabled.isEmpty) {
    return '$guardianName sieht vorerst nichts von dir. Du kannst Freigaben '
        'jederzeit in den Einstellungen ändern.';
  }
  final list = enabled.length == 1
      ? enabled.first
      : '${enabled.sublist(0, enabled.length - 1).join(', ')} und '
            '${enabled.last}';
  return '$guardianName sieht: $list. Du kannst Freigaben jederzeit in den '
      'Einstellungen ändern.';
}

({IconData icon, Color color}) _optionAppearance(String key) {
  return switch (key) {
    GuardianChildSharePermissions.schoolKey => (
      icon: CupertinoIcons.book_fill,
      color: CupertinoColors.systemBlue,
    ),
    GuardianChildSharePermissions.mealKey => (
      icon: Icons.restaurant_rounded,
      color: CupertinoColors.systemOrange,
    ),
    GuardianChildSharePermissions.choirKey => (
      icon: CupertinoIcons.music_note_2,
      color: CupertinoColors.systemPink,
    ),
    GuardianChildSharePermissions.homeworkKey => (
      icon: CupertinoIcons.checkmark_alt_circle_fill,
      color: CupertinoColors.systemGreen,
    ),
    _ => (icon: CupertinoIcons.eye_fill, color: CupertinoColors.systemGrey),
  };
}

/// Gruppierte Liste der Freigaben im Stil der iOS-Einstellungen:
/// farbiges Symbol, Titel mit Beschreibung und nativer Schalter
/// (UISwitch auf iOS 26+, CupertinoSwitch auf aelterem iOS,
/// Material-Switch auf Android).
class GuardianSharePermissionList extends StatelessWidget {
  const GuardianSharePermissionList({
    super.key,
    required this.permissions,
    required this.onChanged,
    this.enabled = true,
    this.showSubtitles = true,
  });

  final GuardianChildSharePermissions permissions;
  final void Function(String key, bool value) onChanged;
  final bool enabled;
  final bool showSubtitles;

  @override
  Widget build(BuildContext context) {
    final options = guardianSharePermissionOptions;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0)
            const AppHairlineDivider.horizontal(
              indent: _GuardianSharePermissionRow.textInset,
            ),
          _GuardianSharePermissionRow(
            optionKey: options[i].key,
            label: options[i].label,
            subtitle: showSubtitles
                ? guardianSharePermissionSubtitle(options[i].key)
                : null,
            value: permissions.isEnabled(options[i].key),
            enabled: enabled,
            onChanged: (value) => onChanged(options[i].key, value),
          ),
        ],
      ],
    );
  }
}

class _GuardianSharePermissionRow extends StatelessWidget {
  const _GuardianSharePermissionRow({
    required this.optionKey,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  static const double _horizontalPadding = AppSpacing.l;
  static const double _iconSize = 30;
  static const double _iconGap = 14;

  /// Einzug der Trennlinie: beginnt wie in iOS unter dem Text.
  static const double textInset = _horizontalPadding + _iconSize + _iconGap;

  final String optionKey;
  final String label;
  final String? subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final appearance = _optionAppearance(optionKey);
    final iconColor = CupertinoDynamicColor.resolve(appearance.color, context);
    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;

    return MergeSemantics(
      child: Semantics(
        toggled: value,
        enabled: enabled,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            _horizontalPadding,
            AppSpacing.xs,
            AppSpacing.m,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: iconColor,
                    shape: AppSquircle.shape(7),
                  ),
                  child: SizedBox.square(
                    dimension: _iconSize,
                    child: Icon(appearance.icon, size: 18, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: _iconGap),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 17,
                          letterSpacing: -0.41,
                          height: 1.2,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (hasSubtitle) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            letterSpacing: -0.08,
                            height: 1.25,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              CNSwitch(
                value: value,
                enabled: enabled,
                color: guardianShareTint(context),
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
