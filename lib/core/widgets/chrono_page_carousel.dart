import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:flutter/material.dart';

/// Gemeinsame Seiten-Komponente: ein horizontal wischbarer [PageView] mit
/// vollen Seiten.
///
/// Die Seitenanzeige übernimmt ein separates Bedienelement (zum Beispiel
/// `ChronoSegmentedSwitcher`), das über [controller] und [onPageChanged] mit
/// dieser Komponente verbunden wird.
///
/// Gesten: Die Komponente nimmt nur horizontale Wischgesten an und verbraucht
/// horizontale [ScrollNotification]s selbst. Vertikales Ziehen von Modals und
/// Scrollen innerhalb einer Seite bleibt unberührt. An der ersten und letzten
/// Seite gibt es keinen Überscroll, der an übergeordnete Scrollables
/// (zum Beispiel den Tages-PageView des Kalenders) weitergereicht würde.
class ChronoPageCarousel extends StatefulWidget {
  const ChronoPageCarousel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.initialPage = 0,
    this.controller,
    this.onPageChanged,
    this.haptics = true,
    this.physics,
  }) : assert(itemCount >= 0);

  /// Anzahl der Seiten.
  final int itemCount;

  /// Baut die Seite [index]. Die Seite füllt die volle Höhe der Komponente.
  final IndexedWidgetBuilder itemBuilder;

  /// Startseite; ohne [controller] wirksam. Mit [controller] gilt dessen
  /// `initialPage`.
  final int initialPage;

  /// Optionaler externer Controller (zum Beispiel um programmatisch zu
  /// blättern). Dann bestimmt der Controller `initialPage`; [initialPage]
  /// dieses Widgets wird ignoriert.
  final PageController? controller;

  /// Wird nach dem Seitenwechsel mit dem neuen Index aufgerufen.
  final ValueChanged<int>? onPageChanged;

  /// Haptik beim Seitenwechsel.
  final bool haptics;

  /// Scroll-Physik; Standard: Plattform-Verhalten (iOS federt, Android
  /// begrenzt) mit seitenweisem Einrasten. Horizontale Scroll-Meldungen
  /// werden ohnehin nicht an äußere Scrollables weitergegeben.
  final ScrollPhysics? physics;

  @override
  State<ChronoPageCarousel> createState() => _ChronoPageCarouselState();
}

class _ChronoPageCarouselState extends State<ChronoPageCarousel> {
  PageController? _ownedController;
  late int _current;

  PageController get _controller => widget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    _current = _clampPage(widget.controller?.initialPage ?? widget.initialPage);
    if (widget.controller == null) {
      _ownedController = PageController(initialPage: _current);
    }
  }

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
      _ownedController = PageController(initialPage: _current);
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

  void _handlePageChanged(int index) {
    if (widget.haptics) AppHaptics.selection();
    setState(() => _current = index);
    widget.onPageChanged?.call(index);
  }

  Widget _buildPage(BuildContext context, int index) {
    // Nur die aktive Seite ist für VoiceOver/TalkBack sichtbar.
    return ExcludeSemantics(
      excluding: index != _current,
      child: widget.itemBuilder(context, index),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Plattform-Standard (iOS federt, Android begrenzt) mit Einrasten. Ohne
    // eigenen Parent hätte der PageView sonst keine Plattform-Physik.
    final physics =
        widget.physics ??
        const PageScrollPhysics().applyTo(
          ScrollConfiguration.of(context).getScrollPhysics(context),
        );

    final pageView = PageView.builder(
      controller: _controller,
      itemCount: widget.itemCount,
      physics: widget.itemCount > 1
          ? physics
          : const NeverScrollableScrollPhysics(),
      onPageChanged: _handlePageChanged,
      itemBuilder: _buildPage,
    );

    // Horizontale Scroll-Meldungen enden hier: Modal-Sheets und der
    // Tages-PageView des Kalenders sollen sie nicht sehen.
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) =>
          notification.metrics.axis == Axis.horizontal,
      child: pageView,
    );
  }
}
