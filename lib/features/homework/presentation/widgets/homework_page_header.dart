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

    final title = Text(
      this.title,
      style: GoogleFonts.libreBaskerville(
        textStyle: Theme.of(context).textTheme.headlineLarge,
        fontSize: 26,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: scheme.onSurface,
      ),
    );
    final addButton = onAddPressed == null
        ? null
        : SizedBox(
            width: _addButtonSize,
            height: _addButtonSize,
            child: AppGlassIconButton(
              onPressed: onAddPressed,
              tooltip: addLabel,
              iconSize: _addIconSize,
              preferMaterial: hideNativeControls,
              icon: Icons.add,
            ),
          );

    if (sectionSwitch == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.s,
          AppSpacing.s,
          AppSpacing.s,
        ),
        child: Row(
          children: [
            Expanded(child: title),
            ?addButton,
          ],
        ),
      );
    }

    // Umschalter mittig und auf Höhe des Plus-Buttons; seitlich bleibt
    // beidseitig Platz für den Button, damit nichts überlappt.
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _addButtonSize),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _addButtonSize + AppSpacing.s,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: sectionSwitch,
              ),
            ),
            if (addButton != null)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(child: addButton),
              ),
          ],
        ),
      ),
    );
  }
}
