import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Abschnitt mit Label und Text, der nach [maxCollapsedLines] per „Mehr anzeigen“
/// inline in der letzten Zeile animiert aufgeklappt wird.
class BottomModalExpandableTextSection extends StatefulWidget {
  const BottomModalExpandableTextSection({
    super.key,
    this.label,
    required this.text,
    this.labelStyle,
    required this.bodyStyle,
    this.maxCollapsedLines = 2,
    this.labelGap = AppSpacing.s,
  });

  final String? label;
  final String text;
  final TextStyle? labelStyle;
  final TextStyle? bodyStyle;
  final int maxCollapsedLines;
  final double labelGap;

  @override
  State<BottomModalExpandableTextSection> createState() =>
      _BottomModalExpandableTextSectionState();
}

class _TextEnv {
  const _TextEnv({
    required this.textDirection,
    required this.textScaler,
    required this.locale,
    required this.textHeightBehavior,
    required this.textWidthBasis,
  });

  final TextDirection textDirection;
  final TextScaler textScaler;
  final Locale? locale;
  final TextHeightBehavior? textHeightBehavior;
  final TextWidthBasis textWidthBasis;
}

class _CollapsedLayout {
  const _CollapsedLayout({
    required this.canExpand,
    required this.prefix,
    this.maxLines,
  });

  final bool canExpand;
  final String prefix;

  /// Zeilenlimit der eingeklappten Darstellung (null = unbegrenzt).
  final int? maxLines;
}

class _BottomModalExpandableTextSectionState
    extends State<BottomModalExpandableTextSection> {
  static const Duration _kExpandDuration = Duration(milliseconds: 280);
  static const Curve _kExpandCurve = Curves.easeInOutCubic;
  static const String _kMoreLabel = ' Mehr anzeigen';
  static const String _kLessLabel = ' Weniger anzeigen';

  bool _expanded = false;
  TapGestureRecognizer? _toggleRecognizer;

  @override
  void didUpdateWidget(covariant BottomModalExpandableTextSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _expanded = false;
    }
  }

  @override
  void dispose() {
    _toggleRecognizer?.dispose();
    super.dispose();
  }

  TextStyle _bodyStyle(BuildContext context) {
    // Exakt der Stil, den die Darstellung verwendet: DefaultTextStyle plus
    // bodyStyle. Messung und Anzeige müssen identisch sein.
    final base = DefaultTextStyle.of(context).style;
    final own = widget.bodyStyle;
    final merged = own == null ? base : base.merge(own);
    // RichText berücksichtigt "Fetter Text" (iOS) nicht von selbst.
    return MediaQuery.boldTextOf(context)
        ? merged.merge(const TextStyle(fontWeight: FontWeight.bold))
        : merged;
  }

  _TextEnv _env(BuildContext context) {
    final defaults = DefaultTextStyle.of(context);
    return _TextEnv(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      textHeightBehavior:
          defaults.textHeightBehavior ??
          DefaultTextHeightBehavior.maybeOf(context),
      textWidthBasis: defaults.textWidthBasis,
    );
  }

  TextPainter _painter(InlineSpan span, _TextEnv env, int? maxLines) {
    return TextPainter(
      text: span,
      textDirection: env.textDirection,
      textScaler: env.textScaler,
      locale: env.locale,
      textHeightBehavior: env.textHeightBehavior,
      textWidthBasis: env.textWidthBasis,
      maxLines: maxLines,
    );
  }

  /// Hell: secondary (dunkles Blau, > 4,5:1 auf dem Sheet). Dunkel: primary
  /// (Beige, > 9:1 auf dem Sheet). Beige allein hätte im Hellmodus ~1,9:1.
  Color _linkColor(ColorScheme scheme) =>
      scheme.brightness == Brightness.light ? scheme.secondary : scheme.primary;

  TextStyle _linkStyle(BuildContext context) {
    final theme = Theme.of(context);
    final base = _bodyStyle(context);
    return base.copyWith(
      fontSize: base.fontSize ?? 17,
      color: _linkColor(theme.colorScheme),
      fontWeight: MediaQuery.boldTextOf(context)
          ? FontWeight.bold
          : FontWeight.w600,
    );
  }

  void _toggleExpanded() {
    setState(() => _expanded = !_expanded);
  }

  TapGestureRecognizer _recognizer() {
    return _toggleRecognizer ??= TapGestureRecognizer()
      ..onTap = _toggleExpanded;
  }

  _CollapsedLayout _collapsedLayout({
    required BuildContext context,
    required double maxWidth,
  }) {
    final effectiveWidth = _effectiveMaxWidth(context, maxWidth);
    if (effectiveWidth <= 0) {
      return _CollapsedLayout(canExpand: false, prefix: widget.text);
    }

    final bodyStyle = _bodyStyle(context);
    final linkStyle = _linkStyle(context);
    final env = _env(context);

    final fullPainter = _painter(
      TextSpan(text: widget.text, style: bodyStyle),
      env,
      null,
    )..layout(maxWidth: effectiveWidth);

    final fullLines = fullPainter.computeLineMetrics().length;
    fullPainter.dispose();
    final canExpand = fullLines > widget.maxCollapsedLines;

    if (!canExpand) {
      return _CollapsedLayout(canExpand: false, prefix: widget.text);
    }

    // Bei extremer Schrift/Enge passt ggf. nicht einmal ein Zeichen samt Link
    // in die Standardzeilenzahl; dann bekommt der eingeklappte Text so viele
    // Zeilen, dass der Link sichtbar bleibt.
    var lines = widget.maxCollapsedLines;
    String? prefix;
    // Obergrenze: Zeilenzahl des vollen Texts (dort passt sicher alles).
    while (prefix == null && lines <= fullLines) {
      prefix = _truncateForInlineAction(
        text: widget.text,
        suffix: _kMoreLabel,
        bodyStyle: bodyStyle,
        actionStyle: linkStyle,
        maxWidth: effectiveWidth,
        maxLines: lines,
        env: env,
      );
      if (prefix == null) lines++;
    }
    if (prefix == null) {
      return _CollapsedLayout(canExpand: false, prefix: widget.text);
    }
    return _CollapsedLayout(canExpand: true, prefix: prefix, maxLines: lines);
  }

  double _effectiveMaxWidth(BuildContext context, double maxWidth) {
    if (maxWidth.isFinite && maxWidth > 0) return maxWidth;
    return MediaQuery.sizeOf(context).width;
  }

  String? _truncateForInlineAction({
    required String text,
    required String suffix,
    required TextStyle bodyStyle,
    required TextStyle actionStyle,
    required double maxWidth,
    required int maxLines,
    required _TextEnv env,
  }) {
    var low = 0;
    var high = text.length;
    var best = '';

    while (low <= high) {
      final mid = (low + high) ~/ 2;
      final candidate = text.substring(0, mid).trimRight();
      if (_fitsInLines(
        span: TextSpan(
          style: bodyStyle,
          children: [
            TextSpan(text: '$candidate…'),
            TextSpan(text: suffix, style: actionStyle),
          ],
        ),
        maxWidth: maxWidth,
        maxLines: maxLines,
        env: env,
      )) {
        best = candidate;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    if (best.isEmpty && text.isNotEmpty) return null;
    return best;
  }

  bool _fitsInLines({
    required InlineSpan span,
    required double maxWidth,
    required int maxLines,
    required _TextEnv env,
  }) {
    final painter = _painter(span, env, null)..layout(maxWidth: maxWidth);
    final fits = painter.computeLineMetrics().length <= maxLines;
    painter.dispose();
    return fits;
  }

  InlineSpan _buildCollapsedSpan(
    BuildContext context,
    _CollapsedLayout layout,
  ) {
    final bodyStyle = _bodyStyle(context);
    final linkStyle = _linkStyle(context);

    if (!layout.canExpand) {
      return TextSpan(text: widget.text, style: bodyStyle);
    }

    return TextSpan(
      style: bodyStyle,
      children: [
        TextSpan(text: '${layout.prefix}…'),
        TextSpan(
          text: _kMoreLabel,
          style: linkStyle,
          recognizer: _recognizer(),
        ),
      ],
    );
  }

  InlineSpan _buildExpandedSpan(BuildContext context) {
    final bodyStyle = _bodyStyle(context);
    final linkStyle = _linkStyle(context);

    return TextSpan(
      style: bodyStyle,
      children: [
        TextSpan(text: widget.text),
        TextSpan(
          text: _kLessLabel,
          style: linkStyle,
          recognizer: _recognizer(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final collapsedLayout = _collapsedLayout(
          context: context,
          maxWidth: constraints.maxWidth,
        );

        final env = _env(context);
        final label = widget.label?.trim();
        final showLabel = label != null && label.isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showLabel) ...[
              Text(label, style: widget.labelStyle),
              SizedBox(height: widget.labelGap),
            ],
            AnimatedSize(
              duration: _kExpandDuration,
              curve: _kExpandCurve,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              child: RichText(
                text: _expanded
                    ? _buildExpandedSpan(context)
                    : _buildCollapsedSpan(context, collapsedLayout),
                textAlign: TextAlign.start,
                textDirection: env.textDirection,
                textScaler: env.textScaler,
                locale: env.locale,
                textHeightBehavior: env.textHeightBehavior,
                textWidthBasis: env.textWidthBasis,
                maxLines: _expanded ? null : collapsedLayout.maxLines,
              ),
            ),
          ],
        );
      },
    );
  }
}
