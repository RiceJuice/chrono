import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_card_image_strip.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_entry_cached_image.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';

/// Bildstreifen für Essen-Karten: feste Breite, Höhe aus dem Bildseitenverhältnis.
///
/// Fehlt das Bild oder lädt es nicht, bleibt der Streifen in der Grundgröße
/// ([AppDimensions.eventCardImageWidth] × [AppDimensions.eventCardImageHeight])
/// und zeigt [CalendarMealImagePlaceholder] statt eines Fehlersymbols.
class CalendarMealCardImageStrip extends StatefulWidget {
  const CalendarMealCardImageStrip({
    super.key,
    required this.entry,
    required this.placeholderColor,
    this.overlayColor,
  });

  final CalendarEntry entry;
  final Color placeholderColor;
  final Color? overlayColor;

  @override
  State<CalendarMealCardImageStrip> createState() =>
      _CalendarMealCardImageStripState();
}

class _CalendarMealCardImageStripState extends State<CalendarMealCardImageStrip> {
  double? _aspectRatio;

  static final SmoothBorderRadius _borderRadius =
      AppSquircle.borderRadius(AppRadius.s);

  double _stripHeightForAspectRatio(double aspectRatio) {
    final width = AppDimensions.eventCardImageWidth;
    final naturalHeight = width / aspectRatio;
    return naturalHeight.clamp(
      AppDimensions.eventCardImageHeight,
      AppDimensions.mealCardImageMaxHeight,
    );
  }

  void _onAspectRatioResolved(double aspectRatio) {
    if (_aspectRatio == aspectRatio) return;
    setState(() => _aspectRatio = aspectRatio);
  }

  @override
  Widget build(BuildContext context) {
    final width = AppDimensions.eventCardImageWidth;
    final height = _aspectRatio != null
        ? _stripHeightForAspectRatio(_aspectRatio!)
        : AppDimensions.eventCardImageHeight;

    return Padding(
      padding: const EdgeInsets.only(left: CalendarCardImageStrip.imageGap),
      child: SizedBox(
        width: width,
        height: height,
        child: ClipSmoothRect(
          radius: _borderRadius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CalendarEntryCachedImage(
                entry: widget.entry,
                placeholderColor: widget.placeholderColor,
                errorPlaceholder: CalendarMealImagePlaceholder(
                  backgroundColor: widget.placeholderColor,
                ),
                onAspectRatioResolved: _onAspectRatioResolved,
              ),
              if (widget.overlayColor != null)
                Positioned.fill(child: ColoredBox(color: widget.overlayColor!)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ruhiger Platzhalter für ein fehlendes Essensbild: neutrale Fläche mit
/// gedämpftem Besteck-Symbol, ohne Fehlersymbol oder Fehlertext.
class CalendarMealImagePlaceholder extends StatelessWidget {
  const CalendarMealImagePlaceholder({
    super.key,
    required this.backgroundColor,
  });

  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final iconColor = Theme.of(
      context,
    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6);
    return Semantics(
      label: 'Kein Bild verfügbar',
      image: true,
      child: ColoredBox(
        color: backgroundColor,
        child: Center(
          child: Icon(Icons.restaurant_outlined, size: 28, color: iconColor),
        ),
      ),
    );
  }
}
