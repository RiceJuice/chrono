import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Gemeinsame Seiten-Komponente mit schwebenden Seitenpunkten.
///
/// Ein horizontal wischbarer [PageView] mit
/// - optionaler angeschnittener Nachbarseite als Vorschau ([viewportFraction]
///   unter 1) und optionaler Skalierung der Nachbarseiten ([neighborScale]),
/// - Seitenpunkten, die unten über dem Inhalt schweben (nur bei mehr als einer
///   Seite),
/// - Semantik „Seite x von y“ mit Seitenwechsel per Increase/Decrease.
///
/// Zwei typische Einsatzarten:
/// - Ganze Modal-Seiten mit Vorschau (Speiseplan-Alternativen):
///   `viewportFraction: 0.9`, `neighborScale: 0.96`, `padEnds: false`.
/// - Volle Seiten ohne Vorschau innerhalb eines Modals (Reise-Ablaufplan):
///   `viewportFraction: 1` (Standard), `neighborScale: 1` (Standard).
///
/// Gesten: Die Komponente nimmt nur horizontale Wischgesten an und verbraucht
/// horizontale [ScrollNotification]s selbst. Vertikales Ziehen von Modals und
/// Scrollen innerhalb einer Seite bleibt unberührt. An der ersten und letzten
/// Seite gibt es keinen Überscroll, der an übergeordnete Scrollables
/// (zum Beispiel den Tages-PageView des Kalenders) weitergereicht würde.
///
/// Seiteninhalte, die unten nicht unter den Punkten verschwinden sollen,
/// reservieren [chronoPageCarouselDotsReserve] als Abstand.
///
/// Mit [respectBottomSafeArea] (Standard) liegen die Punkte über dem unteren
/// Systembereich (Home-Indikator). Der Wert kommt aus der View, weil
/// Modal-Sheets das untere `MediaQuery`-Padding auf 0 setzen.
class ChronoPageCarousel extends StatefulWidget {
  const ChronoPageCarousel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.initialPage = 0,
    this.controller,
    this.viewportFraction = 1.0,
    this.neighborScale = 1.0,
    this.padEnds = true,
    this.onPageChanged,
    this.showDots = true,
    this.dotsBottomInset = AppSpacing.m,
    this.respectBottomSafeArea = true,
    this.activeDotColor,
    this.haptics = true,
    this.pageLabelBuilder,
    this.physics,
  }) : assert(itemCount >= 0),
       assert(viewportFraction > 0 && viewportFraction <= 1),
       assert(neighborScale > 0 && neighborScale <= 1);

  /// Anzahl der Seiten.
  final int itemCount;

  /// Baut die Seite [index]. Die Seite füllt die volle Höhe der Komponente.
  final IndexedWidgetBuilder itemBuilder;

  /// Startseite; ohne [controller] wirksam. Mit [controller] gilt dessen
  /// `initialPage`.
  final int initialPage;

  /// Optionaler externer Controller (zum Beispiel um programmatisch zu
  /// blättern). Dann bestimmt der Controller `viewportFraction` und
  /// `initialPage`; [viewportFraction] und [initialPage] dieses Widgets werden
  /// dann ignoriert.
  final PageController? controller;

  /// Anteil der Breite, den eine Seite einnimmt. Unter 1 ragt die nächste
  /// Seite angeschnitten ins Bild.
  final double viewportFraction;

  /// Kleinster Skalierungsfaktor der Nachbarseiten (1 = keine Skalierung).
  final double neighborScale;

  /// Bei `false` sitzt die erste Seite bündig links und die letzte bündig
  /// rechts; die Nachbarseite ragt dann nur auf einer Seite herein. Sinnvoll
  /// zusammen mit [viewportFraction] unter 1.
  final bool padEnds;

  /// Wird nach dem Seitenwechsel mit dem neuen Index aufgerufen.
  final ValueChanged<int>? onPageChanged;

  /// Seitenpunkte anzeigen (erscheinen weiterhin nur bei mehr als einer Seite).
  final bool showDots;

  /// Abstand der Punkte zum unteren Rand der Komponente.
  final double dotsBottomInset;

  /// Addiert den unteren Systembereich der View zu [dotsBottomInset].
  final bool respectBottomSafeArea;

  /// Farbe der aktiven Seite; Standard ist die Primärfarbe des Themes.
  final Color? activeDotColor;

  /// Haptik beim Seitenwechsel (wie im Bild-Karussell des Detail-Modals).
  final bool haptics;

  /// Semantik-Wert der Seitenpunkte (Label „Seitenwechsel“); Standard: „Seite x von y“ (x ab 1).
  final String Function(int page, int total)? pageLabelBuilder;

  /// Scroll-Physik; Standard: Plattform-Verhalten (iOS federt, Android
  /// begrenzt) mit seitenweisem Einrasten. Horizontale Scroll-Meldungen
  /// werden ohnehin nicht an äußere Scrollables weitergegeben.
  final ScrollPhysics? physics;

  @override
  State<ChronoPageCarousel> createState() => _ChronoPageCarouselState();
}

/// Höhe, die Seiteninhalte unten freihalten sollten, damit die schwebenden
/// Punkte keinen Text überdecken.
const double kChronoPageCarouselDotsReserve = 52;

double _bottomSafeArea(BuildContext context) =>
    MediaQueryData.fromView(View.of(context)).viewPadding.bottom;

/// Abstand, den Seiteninhalte unten freihalten sollten:
/// [kChronoPageCarouselDotsReserve] plus (optional) unterer Systembereich.
double chronoPageCarouselDotsReserve(
  BuildContext context, {
  bool respectBottomSafeArea = true,
}) =>
    kChronoPageCarouselDotsReserve +
    (respectBottomSafeArea ? _bottomSafeArea(context) : 0);

class _ChronoPageCarouselState extends State<ChronoPageCarousel> {
  PageController? _ownedController;
  late int _current;

  PageController get _controller => widget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    _current = _clampPage(widget.controller?.initialPage ?? widget.initialPage);
    if (widget.controller == null) _ownedController = _createOwned();
  }

  PageController _createOwned() => PageController(
    initialPage: _clampPage(widget.initialPage),
    viewportFraction: widget.viewportFraction,
  );

  int _clampPage(int page) {
    if (widget.itemCount <= 0) return 0;
    return page.clamp(0, widget.itemCount - 1);
  }

  @override
  void didUpdateWidget(covariant ChronoPageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == null && widget.controller != null) {
      _ownedController?.dispose();
      _ownedController = null;
    } else if (oldWidget.controller != null && widget.controller == null) {
      _ownedController = PageController(
        initialPage: _current,
        viewportFraction: widget.viewportFraction,
      );
    } else if (widget.controller == null &&
        oldWidget.viewportFraction != widget.viewportFraction) {
      _ownedController?.dispose();
      _ownedController = PageController(
        initialPage: _current,
        viewportFraction: widget.viewportFraction,
      );
    }
    if (_current >= widget.itemCount && widget.itemCount > 0) {
      _current = widget.itemCount - 1;
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  double _pageValue() {
    final controller = _controller;
    if (controller.hasClients && controller.positions.length == 1) {
      final page = controller.page;
      if (page != null) return page;
    }
    return _current.toDouble();
  }

  void _handlePageChanged(int index) {
    if (widget.haptics) HapticFeedback.mediumImpact();
    setState(() => _current = index);
    widget.onPageChanged?.call(index);
  }

  Widget _buildPage(BuildContext context, int index) {
    // Nur die aktive Seite ist für VoiceOver/TalkBack sichtbar; die
    // angeschnittene Vorschau bleibt rein visuell.
    final child = ExcludeSemantics(
      excluding: index != _current,
      child: widget.itemBuilder(context, index),
    );
    if (widget.neighborScale >= 1) return child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final page = _pageValue();
        final distance = (page - index).abs().clamp(0.0, 1.0);
        final scale = 1 - (1 - widget.neighborScale) * distance;
        final alignment = index < page
            ? Alignment.centerLeft
            : index > page
            ? Alignment.centerRight
            : Alignment.center;
        return Transform.scale(
          scale: scale,
          alignment: alignment,
          child: child,
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final multiple = widget.itemCount > 1;

    // Plattform-Standard (iOS federt, Android begrenzt) mit Einrasten. Ohne
    // eigenen Parent hätte der PageView sonst keine Plattform-Physik.
    final physics =
        widget.physics ??
        const PageScrollPhysics().applyTo(
          ScrollConfiguration.of(context).getScrollPhysics(context),
        );

    Widget pageView = PageView.builder(
      controller: _controller,
      padEnds: widget.padEnds,
      itemCount: widget.itemCount,
      physics: multiple ? physics : const NeverScrollableScrollPhysics(),
      onPageChanged: _handlePageChanged,
      itemBuilder: _buildPage,
    );

    // Horizontale Scroll-Meldungen enden hier: Modal-Sheets und der
    // Tages-PageView des Kalenders sollen sie nicht sehen.
    pageView = NotificationListener<ScrollNotification>(
      onNotification: (notification) =>
          notification.metrics.axis == Axis.horizontal,
      child: pageView,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        pageView,
        if (multiple && widget.showDots)
          Positioned(
            left: 0,
            right: 0,
            bottom:
                widget.dotsBottomInset +
                (widget.respectBottomSafeArea ? _bottomSafeArea(context) : 0),
            child: Center(child: _buildDots(context)),
          ),
      ],
    );
  }

  Widget _buildDots(BuildContext context) {
    return ChronoPageDots(
      controller: _controller,
      itemCount: widget.itemCount,
      fallbackPage: _current,
      activeDotColor: widget.activeDotColor,
      pageLabelBuilder: widget.pageLabelBuilder,
    );
  }
}

/// Schwebende Seitenpunkte (Kapsel mit einem Punkt je Seite) für einen
/// [PageController]. Wird von [ChronoPageCarousel] genutzt und kann allein
/// verwendet werden, wenn die Punkte nicht im Seiteninhalt, sondern an
/// anderer Stelle (zum Beispiel am unteren Rand eines scrollenden Sheets)
/// sitzen sollen.
class ChronoPageDots extends StatelessWidget {
  const ChronoPageDots({
    super.key,
    required this.controller,
    required this.itemCount,
    this.fallbackPage = 0,
    this.activeDotColor,
    this.pageLabelBuilder,
  });

  final PageController controller;
  final int itemCount;

  /// Aktive Seite, solange der Controller noch keinen PageView trägt.
  final int fallbackPage;
  final Color? activeDotColor;
  final String Function(int page, int total)? pageLabelBuilder;

  double _pageValue() {
    if (controller.hasClients && controller.positions.length == 1) {
      final page = controller.page;
      if (page != null) return page;
    }
    return fallbackPage.toDouble();
  }

  String _label(int page) {
    final builder = pageLabelBuilder;
    return builder != null
        ? builder(page, itemCount)
        : 'Seite ${page + 1} von $itemCount';
  }

  void _animateTo(int page) {
    if (!controller.hasClients) return;
    controller.animateToPage(
      page.clamp(0, itemCount - 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeColor = activeDotColor ?? scheme.primary;
    final inactiveColor = scheme.onSurface.withValues(alpha: 0.28);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final active = _pageValue().round().clamp(0, itemCount - 1);
        return Semantics(
          container: true,
          label: 'Seitenwechsel',
          value: _label(active),
          increasedValue: active < itemCount - 1 ? _label(active + 1) : null,
          decreasedValue: active > 0 ? _label(active - 1) : null,
          onIncrease: active < itemCount - 1
              ? () => _animateTo(active + 1)
              : null,
          onDecrease: active > 0 ? () => _animateTo(active - 1) : null,
          child: ExcludeSemantics(
            child: DecoratedBox(
              key: const ValueKey('chrono_page_carousel_dots'),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                  width: 0.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s,
                  vertical: AppSpacing.s,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(itemCount, (index) {
                    final selected = index == active;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: AnimatedContainer(
                        key: ValueKey('chrono_page_dot_$index'),
                        duration: const Duration(milliseconds: 180),
                        width: selected ? 24 : 12,
                        height: 4,
                        decoration: BoxDecoration(
                          color: selected ? activeColor : inactiveColor,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
