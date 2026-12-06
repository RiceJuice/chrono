import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/app_dialog.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart'
    show CNButton, CNButtonConfig, CNButtonStyle, PlatformVersion;
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../domain/models/guardian_child_link.dart';
import '../../domain/models/guardian_child_share_permissions.dart';
import 'guardian_share_permission_list.dart';

class GuardianLinkConfirmResult {
  const GuardianLinkConfirmResult({
    required this.accept,
    required this.sharePermissions,
  });

  final bool? accept;
  final GuardianChildSharePermissions sharePermissions;
}

/// Zeigt die Eltern-Kind-Anfrage als iOS-artiges Sheet.
///
/// Das Sheet laesst sich nicht wegwischen: Das Kind entscheidet bewusst
/// zwischen Verknuepfen und Ablehnen.
Future<GuardianLinkConfirmResult?> showGuardianLinkConfirmDialog(
  BuildContext context, {
  required GuardianChildLink link,
  String? guardianNameOverride,
}) {
  final guardianName = _resolveGuardianName(link, guardianNameOverride);

  return AppModalSheet.show<GuardianLinkConfirmResult>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (context) => GuardianLinkConfirmSheet(guardianName: guardianName),
  );
}

String _resolveGuardianName(
  GuardianChildLink link,
  String? guardianNameOverride,
) {
  final override = guardianNameOverride?.trim();
  if (override != null && override.isNotEmpty) return override;
  return link.guardianDisplayName;
}

bool _useNativeGlass() {
  if (kIsWeb) return false;
  final isApple =
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  return isApple && PlatformVersion.shouldUseNativeGlass;
}

class GuardianLinkConfirmSheet extends StatefulWidget {
  const GuardianLinkConfirmSheet({super.key, required this.guardianName});

  final String guardianName;

  @override
  State<GuardianLinkConfirmSheet> createState() =>
      _GuardianLinkConfirmSheetState();
}

class _GuardianLinkConfirmSheetState extends State<GuardianLinkConfirmSheet> {
  GuardianChildSharePermissions _permissions =
      GuardianChildSharePermissions.minimal;
  bool _closing = false;

  void _togglePermission(String key, bool value) {
    setState(() {
      _permissions = switch (key) {
        GuardianChildSharePermissions.schoolKey => _permissions.copyWith(
          shareSchool: value,
        ),
        GuardianChildSharePermissions.mealKey => _permissions.copyWith(
          shareMeal: value,
        ),
        GuardianChildSharePermissions.choirKey => _permissions.copyWith(
          shareChoir: value,
        ),
        GuardianChildSharePermissions.homeworkKey => _permissions.copyWith(
          shareHomework: value,
        ),
        _ => _permissions.copyWith(extra: {..._permissions.extra, key: value}),
      };
    });
  }

  void _pop(bool accept) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(
      GuardianLinkConfirmResult(accept: accept, sharePermissions: _permissions),
    );
  }

  void _accept() {
    AppHaptics.medium();
    _pop(true);
  }

  Future<void> _decline() async {
    if (_closing) return;
    AppHaptics.selection();
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: 'Anfrage ablehnen?',
      message:
          '${widget.guardianName} wird nicht mit dir verknüpft und '
          'erhält keinen Zugriff auf deine Daten.',
      confirmLabel: 'Ablehnen',
      confirmRole: AppDialogActionRole.destructive,
    );
    if (!mounted || !confirmed) return;
    _pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final view = appSheetViewMediaQuery(context);
    final bottomInset = view.viewPadding.bottom > 0
        ? view.viewPadding.bottom
        : AppSpacing.xl;
    final maxHeight = appSheetHeightBelowSystemUi(context) - AppSpacing.xl;

    return AppModalSheetChrome(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                36,
                AppSpacing.xl,
                AppSpacing.l,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _RequestHeader(guardianName: widget.guardianName),
                  const SizedBox(height: 28),
                  _GroupedSection(
                    header: 'Freigaben',
                    footer: guardianShareSummary(
                      guardianName: widget.guardianName,
                      permissions: _permissions,
                    ),
                    child: GuardianSharePermissionList(
                      permissions: _permissions,
                      enabled: !_closing,
                      onChanged: _togglePermission,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.s,
              AppSpacing.xl,
              bottomInset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PrimaryActionButton(label: 'Verknüpfen', onPressed: _accept),
                const SizedBox(height: AppSpacing.xs),
                _SecondaryActionButton(
                  label: 'Ablehnen',
                  color: CupertinoDynamicColor.resolve(
                    CupertinoColors.systemRed,
                    context,
                  ),
                  onPressed: _decline,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestHeader extends StatelessWidget {
  const _RequestHeader({required this.guardianName});

  final String guardianName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = guardianShareTint(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: 76,
              child: Icon(CupertinoIcons.person_2_fill, size: 38, color: tint),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'Eltern-Verknüpfung',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            height: 1.15,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: guardianName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const TextSpan(
                text:
                    ' möchte sich als Elternteil mit dir verknüpfen. '
                    'Lege fest, was dein Elternteil in Chrono sehen darf.',
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: AppDialogTypography.lead(theme).copyWith(fontSize: 16),
        ),
      ],
    );
  }
}

/// Inset-Grouped-Abschnitt mit Kopf- und Fusszeile wie in iOS.
class _GroupedSection extends StatelessWidget {
  const _GroupedSection({
    required this.header,
    required this.footer,
    required this.child,
  });

  final String header;
  final String footer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.l,
            0,
            AppSpacing.l,
            AppSpacing.s - 2,
          ),
          child: Semantics(
            header: true,
            child: Text(
              header.toUpperCase(),
              style: AppDialogTypography.sectionLabel(theme).copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.08,
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: ShapeDecoration(
            color: scheme.surfaceContainerHigh,
            shape: AppSquircle.shape(AppRadius.dialog),
          ),
          child: ClipSmoothRect(
            radius: AppSquircle.borderRadius(AppRadius.dialog),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: child,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.l,
            AppSpacing.s,
            AppSpacing.l,
            0,
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Text(footer, style: AppDialogTypography.hint(theme)),
          ),
        ),
      ],
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  static const double _height = 52;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = guardianShareTint(context);
    final onTint = theme.brightness == Brightness.dark
        ? Colors.black
        : Colors.white;

    if (_useNativeGlass()) {
      return CNButton(
        label: label,
        tint: tint,
        onPressed: onPressed,
        config: CNButtonConfig(
          style: CNButtonStyle.prominentGlass,
          minHeight: _height,
          labelColor: onTint,
          labelFontWeight: FontWeight.w600,
        ),
      );
    }

    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: tint,
        foregroundColor: onTint,
        minimumSize: const Size.fromHeight(_height),
        shape: const StadiumBorder(),
        textStyle: theme.textTheme.bodyLarge?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.41,
        ),
      ),
      child: Text(label),
    );
  }
}

class _SecondaryActionButton extends StatelessWidget {
  const _SecondaryActionButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
        textStyle: theme.textTheme.bodyLarge?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.41,
        ),
      ),
      child: Text(label),
    );
  }
}
