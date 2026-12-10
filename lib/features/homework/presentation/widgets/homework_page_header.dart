import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/app_glass_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeworkPageHeader extends StatelessWidget {
  const HomeworkPageHeader({
    super.key,
    this.onAddPressed,
    this.title = 'Hausaufgaben',
    this.hideNativeControls = false,
    this.addLabel = 'Neue Hausaufgabe',
    this.sectionSwitch,
  });

  static const _addButtonSize = 56.0;
  static const _addIconSize = 24.0;

  final VoidCallback? onAddPressed;
  final String title;
  final String addLabel;
  final Widget? sectionSwitch;
  final bool hideNativeControls;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.s,
        AppSpacing.s,
        AppSpacing.s,
      ),
      child: Row(
        children: [
          Expanded(
            child: sectionSwitch != null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: sectionSwitch,
                    ),
                  )
                : Text(
                    title,
                    style: GoogleFonts.libreBaskerville(
                      textStyle: Theme.of(context).textTheme.headlineLarge,
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                      color: scheme.onSurface,
                    ),
                  ),
          ),
          if (onAddPressed != null)
            SizedBox(
              width: _addButtonSize,
              height: _addButtonSize,
              child: AppGlassIconButton(
                onPressed: onAddPressed,
                tooltip: addLabel,
                iconSize: _addIconSize,
                preferMaterial: hideNativeControls,
                icon: Icons.add,
              ),
            ),
        ],
      ),
    );
  }
}
