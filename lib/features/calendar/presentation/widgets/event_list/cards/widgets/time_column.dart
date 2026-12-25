import 'package:chronoapp/features/calendar/domain/calendar_entry_time_rows.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_week_layout_tokens.dart';
import 'package:flutter/material.dart';

class TimeColumn extends StatelessWidget {
  const TimeColumn({
    super.key,
    required this.entry,
    this.textColor,

    /// Start- und Endzeit an Ober- und Unterkante der verfügbaren Höhe
    /// (sinnvoll neben gestrecktem Karteninhalt, z. B. [BaseCalendarCard]).
    this.alignToContentHeight = false,
    this.suppressEdgeNudge = false,
    this.day,
  });

  final CalendarEntry entry;

  /// Tag der Liste (lokal). Bei Reisen entscheidet er, welche Zeiten die
  /// Spalte zeigt; `null` zeigt alle Zeiten des Termins.
  final DateTime? day;
  final Color? textColor;
  final bool alignToContentHeight;

  /// Kein negativer [Transform.translate] am linken Rand (Sheet-Header-Vorschau).
  final bool suppressEdgeNudge;

  static const double _phoneEdgeNudge = 5;
  static const double _phoneTimePairGap = 5;

  @override
  Widget build(BuildContext context) {
    final narrow = calendarIsPhoneLayout(context);
    // Gleich breite Ziffern, damit die Karten daneben bündig beginnen.
    final baseStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: textColor,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final textStyle = narrow
        ? baseStyle?.copyWith(
            fontSize: (baseStyle.fontSize ?? 14) * 0.93,
            height: 1.05,
          )
        : baseStyle;

    final rows = calendarEntryTimeRows(entry, day: day);
    final markerStyle = textStyle?.copyWith(
      fontSize: (textStyle.fontSize ?? 14) * 0.85,
    );
    final texts = <Widget>[
      for (final row in rows)
        Text(
          row.text,
          style: row.kind == CalendarTimeRowKind.marker
              ? markerStyle
              : textStyle,
        ),
    ];
    final spread = rows.length > 1;

    Widget column = Column(
      mainAxisAlignment: alignToContentHeight && spread
          ? (narrow ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween)
          : MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: alignToContentHeight ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (var i = 0; i < texts.length; i++) ...[
          if (i > 0 && narrow && alignToContentHeight)
            const SizedBox(height: _phoneTimePairGap),
          texts[i],
        ],
      ],
    );

    // Breite einer Endzeit mit Strich („– 00:00“) als Mindestbreite, damit
    // Karten mit „Start“/„Ende“ bündig mit eintägigen Karten stehen.
    final widthProbe = TextPainter(
      text: TextSpan(text: '– 00:00', style: textStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    column = ConstrainedBox(
      constraints: BoxConstraints(minWidth: widthProbe.width.ceilToDouble()),
      child: column,
    );
    widthProbe.dispose();

    column = Semantics(
      container: true,
      label: rows
          .map((r) => r.semanticsLabel)
          .where((label) => label.isNotEmpty)
          .join(' '),
      excludeSemantics: true,
      child: column,
    );

    if (narrow && !suppressEdgeNudge) {
      column = Transform.translate(
        offset: const Offset(-_phoneEdgeNudge, 0),
        child: column,
      );
    }

    return column;
  }
}
