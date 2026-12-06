import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/app_hairline_divider.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';

import 'event_form_style.dart';

/// Gruppierte Formular-Zeilen im Stil einer iOS-Inset-Grouped-Liste.
///
/// Optional mit Abschnittstitel ([header]) ueber und Hinweis ([footer]) unter
/// der Gruppe. Trennlinien sind wie bei iOS nur links eingerueckt.
class EventFormIsland extends StatelessWidget {
  const EventFormIsland({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.dividerIndent = AppSpacing.l,
  });

  final List<Widget> children;
  final String? header;
  final String? footer;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final group = DecoratedBox(
      decoration: ShapeDecoration(
        color: eventFormGroupBackground(context),
        shape: AppSquircle.shape(AppRadius.l),
      ),
      child: ClipSmoothRect(
        radius: AppSquircle.borderRadius(AppRadius.l),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _withDividers(),
          ),
        ),
      ),
    );

    if (header == null && footer == null) return group;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null) EventFormSectionHeader(label: header!),
        group,
        if (footer != null) EventFormSectionFooter(text: footer!),
      ],
    );
  }

  List<Widget> _withDividers() {
    final dividedChildren = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) {
        dividedChildren.add(
          Padding(
            padding: EdgeInsets.only(left: dividerIndent),
            child: const AppHairlineDivider.horizontal(),
          ),
        );
      }
      dividedChildren.add(children[index]);
    }
    return dividedChildren;
  }
}

/// Abschnittstitel ueber einer Gruppe (iOS: footnote, Grossbuchstaben).
class EventFormSectionHeader extends StatelessWidget {
  const EventFormSectionHeader({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.l,
        0,
        AppSpacing.l,
        AppSpacing.s - 2,
      ),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.08,
          color: eventFormSecondaryLabel(context),
        ),
      ),
    );
  }
}

/// Erklaerender Hinweis unter einer Gruppe (iOS: footnote).
class EventFormSectionFooter extends StatelessWidget {
  const EventFormSectionFooter({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.l,
        AppSpacing.s - 2,
        AppSpacing.l,
        0,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: 13,
          height: 1.3,
          letterSpacing: -0.08,
          color: eventFormSecondaryLabel(context),
        ),
      ),
    );
  }
}
