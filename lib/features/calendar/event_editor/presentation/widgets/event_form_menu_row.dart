import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'event_form_island_row.dart';
import 'event_form_style.dart';

/// Eintrag eines Auswahlmenues im Termin-Editor.
class EventFormMenuOption<T> {
  const EventFormMenuOption({
    required this.value,
    required this.label,
    this.dotColor,
  });

  final T value;
  final String label;

  /// Optionaler Farbpunkt (z. B. Fachfarbe).
  final Color? dotColor;
}

/// Listenzeile mit Einzelauswahl als Pull-down-Menue (wie in iOS-Einstellungen).
///
/// iOS/macOS 26+: natives UIMenu. iOS < 26: Action-Sheet. Sonst Material-Menue.
/// Mit [noneLabel] gibt es einen Eintrag ohne Auswahl, der `null` liefert.
class EventFormMenuRow<T> extends StatelessWidget {
  const EventFormMenuRow({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.noneLabel,
    this.placeholder = 'Auswählen',
  });

  final String label;
  final List<EventFormMenuOption<T>> options;
  final T? selected;
  final ValueChanged<T?> onSelected;
  final String? noneLabel;
  final String placeholder;

  /// Lange Werte kuerzen, damit das Menue neben dem Label Platz hat.
  static const int _maxValueChars = 26;

  EventFormMenuOption<T>? get _selectedOption {
    for (final option in options) {
      if (option.value == selected) return option;
    }
    return null;
  }

  String get _valueLabel {
    final option = _selectedOption;
    final text = option?.label ?? noneLabel ?? placeholder;
    if (text.length <= _maxValueChars) return text;
    return '${text.substring(0, _maxValueChars - 1).trimRight()}…';
  }

  void _select(int index) {
    final offset = noneLabel == null ? 0 : 1;
    if (noneLabel != null && index == 0) {
      if (selected == null) return;
      AppHaptics.selection();
      onSelected(null);
      return;
    }
    final optionIndex = index - offset;
    if (optionIndex < 0 || optionIndex >= options.length) return;
    final value = options[optionIndex].value;
    if (value == selected) return;
    AppHaptics.selection();
    onSelected(value);
  }

  @override
  Widget build(BuildContext context) {
    if (eventFormUsesNativeMenus(context)) {
      return _buildNative(context);
    }
    if (eventFormUsesCupertino(context)) {
      return EventFormIslandRow(
        label: label,
        trailing: _ValueWithChevron(text: _valueLabel),
        onTap: () => _showActionSheet(context),
      );
    }
    return _buildMaterial(context);
  }

  Widget _buildNative(BuildContext context) {
    final secondary = eventFormSecondaryLabel(context);
    return EventFormIslandRow(
      label: label,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: CNPopupMenuButton(
              buttonLabel: _valueLabel,
              tint: secondary,
              height: 32,
              shrinkWrap: true,
              buttonStyle: CNButtonStyle.plain,
              preserveTopToBottomOrder: true,
              items: [
                if (noneLabel != null) ...[
                  CNPopupMenuItem(label: noneLabel!, checked: selected == null),
                  const CNPopupMenuDivider(),
                ],
                for (final option in options)
                  CNPopupMenuItem(
                    label: option.label,
                    checked: option.value == selected,
                    customIcon: option.dotColor == null ? null : Icons.circle,
                    iconColor: option.dotColor,
                  ),
              ],
              onSelected: _select,
            ),
          ),
          IgnorePointer(
            child: Icon(
              CupertinoIcons.chevron_up_chevron_down,
              size: 14,
              color: secondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showActionSheet(BuildContext context) async {
    final entries = <String>[?noneLabel, for (final o in options) o.label];
    final index = await showCupertinoModalPopup<int>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(label),
        actions: [
          for (var i = 0; i < entries.length; i++)
            CupertinoActionSheetAction(
              isDefaultAction: _isSelectedIndex(i),
              onPressed: () => Navigator.of(sheetContext).pop(i),
              child: Text(entries[i]),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: const Text('Abbrechen'),
        ),
      ),
    );
    if (index != null) _select(index);
  }

  bool _isSelectedIndex(int index) {
    if (noneLabel != null) {
      if (index == 0) return selected == null;
      return options[index - 1].value == selected;
    }
    return options[index].value == selected;
  }

  Widget _buildMaterial(BuildContext context) {
    final entries = <String>[?noneLabel, for (final o in options) o.label];
    return PopupMenuButton<int>(
      tooltip: label,
      position: PopupMenuPosition.under,
      onSelected: _select,
      itemBuilder: (_) => [
        for (var i = 0; i < entries.length; i++)
          CheckedPopupMenuItem<int>(
            value: i,
            checked: _isSelectedIndex(i),
            child: Text(entries[i]),
          ),
      ],
      child: EventFormIslandRow(
        label: label,
        trailing: _ValueWithChevron(text: _valueLabel),
      ),
    );
  }
}

class _ValueWithChevron extends StatelessWidget {
  const _ValueWithChevron({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final secondary = eventFormSecondaryLabel(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: eventFormBodyStyle(context).copyWith(color: secondary),
          ),
        ),
        const SizedBox(width: AppSpacing.xs + 2),
        Icon(
          CupertinoIcons.chevron_up_chevron_down,
          size: 14,
          color: secondary,
        ),
      ],
    );
  }
}
