import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/app_hairline_divider.dart';
import 'package:flutter/cupertino.dart';

import 'event_form_island_row.dart';
import 'event_form_menu_row.dart';
import 'event_form_style.dart';

/// Mehrfachauswahl als aufklappbare Liste mit Haekchen (wie iOS-Wiederholung).
class EventFormChecklistRow<T> extends StatefulWidget {
  const EventFormChecklistRow({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.emptyLabel = 'Keine',
    this.allLabel,
    this.requireOne = false,
    this.summaryFor,
  });

  final String label;
  final List<EventFormMenuOption<T>> options;
  final Set<T> selected;
  final ValueChanged<Set<T>> onChanged;
  final String emptyLabel;

  /// Zusammenfassung, wenn alle Optionen gewaehlt sind (z. B. „Alle").
  final String? allLabel;

  /// Verhindert, dass die letzte Auswahl abgewaehlt wird.
  final bool requireOne;

  /// Eigene Kurzfassung der Auswahl fuer die Zeile.
  final String Function(List<EventFormMenuOption<T>> selected)? summaryFor;

  @override
  State<EventFormChecklistRow<T>> createState() =>
      _EventFormChecklistRowState<T>();
}

class _EventFormChecklistRowState<T> extends State<EventFormChecklistRow<T>> {
  static const _duration = Duration(milliseconds: 280);
  static const _curve = Curves.easeInOutCubic;

  bool _expanded = false;

  String get _summary {
    final chosen = [
      for (final option in widget.options)
        if (widget.selected.contains(option.value)) option,
    ];
    if (chosen.isEmpty) return widget.emptyLabel;
    if (widget.allLabel != null && chosen.length == widget.options.length) {
      return widget.allLabel!;
    }
    final custom = widget.summaryFor;
    if (custom != null) return custom(chosen);
    return chosen.map((o) => o.label).join(', ');
  }

  void _toggleExpanded() {
    AppHaptics.expandToggle(opening: !_expanded);
    setState(() => _expanded = !_expanded);
  }

  void _toggle(T value) {
    final next = Set<T>.from(widget.selected);
    if (next.contains(value)) {
      if (widget.requireOne && next.length == 1) return;
      next.remove(value);
    } else {
      next.add(value);
    }
    AppHaptics.selection();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final secondary = eventFormSecondaryLabel(context);
    final tint = eventFormTint(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EventFormIslandRow(
          label: widget.label,
          onTap: _toggleExpanded,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: eventFormBodyStyle(
                    context,
                  ).copyWith(color: _expanded ? tint : secondary),
                ),
              ),
              const SizedBox(width: AppSpacing.xs + 2),
              AnimatedRotation(
                turns: _expanded ? 0.25 : 0,
                duration: _duration,
                curve: _curve,
                child: Icon(
                  CupertinoIcons.chevron_forward,
                  size: 15,
                  color: CupertinoColors.tertiaryLabel.resolveFrom(context),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: _duration,
          curve: _curve,
          alignment: Alignment.topCenter,
          child: _expanded
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final option in widget.options) ...[
                      const Padding(
                        padding: EdgeInsets.only(left: AppSpacing.l * 2),
                        child: AppHairlineDivider.horizontal(),
                      ),
                      _ChecklistOptionRow(
                        label: option.label,
                        dotColor: option.dotColor,
                        checked: widget.selected.contains(option.value),
                        onTap: () => _toggle(option.value),
                      ),
                    ],
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _ChecklistOptionRow extends StatelessWidget {
  const _ChecklistOptionRow({
    required this.label,
    required this.checked,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final bool checked;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      child: EventFormPressable(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.l * 2,
              AppSpacing.xs,
              AppSpacing.l,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s),
                ],
                Expanded(
                  child: Text(label, style: eventFormBodyStyle(context)),
                ),
                AnimatedOpacity(
                  opacity: checked ? 1 : 0,
                  duration: const Duration(milliseconds: 120),
                  child: Icon(
                    CupertinoIcons.checkmark_alt,
                    size: 20,
                    color: eventFormTint(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
