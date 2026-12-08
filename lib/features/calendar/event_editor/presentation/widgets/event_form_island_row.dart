import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'event_form_style.dart';

/// Zeile mit Label links und interaktivem Inhalt rechts (iOS-Listenzeile).
class EventFormIslandRow extends StatelessWidget {
  const EventFormIslandRow({
    super.key,
    required this.label,
    required this.trailing,
    this.leading,
    this.onTap,
  });

  /// Mindesthoehe einer Listenzeile (Apple HIG).
  static const double minHeight = 48;

  final String label;
  final Widget trailing;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.l,
          vertical: AppSpacing.xs + 2,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: AppSpacing.m),
            ],
            Text(label, style: eventFormBodyStyle(context)),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) return row;
    return EventFormPressable(onTap: onTap!, child: row);
  }
}

/// Tippbare Zeile: auf Apple-Geraeten nur Hervorhebung, ohne Material-Welle.
class EventFormPressable extends StatelessWidget {
  const EventFormPressable({
    super.key,
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!eventFormUsesCupertino(context)) {
      return InkWell(onTap: onTap, child: child);
    }
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      highlightColor: CupertinoColors.systemFill.resolveFrom(context),
      child: child,
    );
  }
}
