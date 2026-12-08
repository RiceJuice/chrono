import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../event_form_style.dart';

/// Randloses Textfeld fuer Insel-Gruppen (ohne eigenen Hintergrund).
///
/// Auf Apple-Geraeten ein [CupertinoTextField] mit iOS-Typografie.
class EventFormTextField extends StatelessWidget {
  const EventFormTextField({
    super.key,
    required this.hint,
    required this.controller,
    this.maxLines = 1,
    this.minLines,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.sentences,
  });

  final String hint;
  final TextEditingController controller;
  final int maxLines;
  final int? minLines;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;

  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: AppSpacing.l,
    vertical: AppSpacing.m + 1,
  );

  @override
  Widget build(BuildContext context) {
    final style = eventFormBodyStyle(context);
    final placeholderStyle = style.copyWith(
      color: CupertinoColors.placeholderText.resolveFrom(context),
    );
    final isMultiline = maxLines > 1;

    if (eventFormUsesCupertino(context)) {
      return CupertinoTextField(
        controller: controller,
        placeholder: hint,
        placeholderStyle: placeholderStyle,
        style: style,
        padding: _padding,
        decoration: null,
        minLines: isMultiline ? (minLines ?? 1) : null,
        maxLines: maxLines,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        keyboardType: isMultiline ? TextInputType.multiline : null,
      );
    }

    return TextField(
      controller: controller,
      minLines: isMultiline ? (minLines ?? 1) : null,
      maxLines: maxLines,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      style: style,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: style.copyWith(color: eventFormSecondaryLabel(context)),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        isDense: true,
        contentPadding: _padding,
      ),
    );
  }
}
