import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ein Tab der nativen iOS-26-Tab-Bar ([IosGlassTabBar]).
@immutable
class IosGlassTabBarItem {
  const IosGlassTabBarItem({
    required this.label,
    required this.symbol,
    String? activeSymbol,
    this.image,
    this.imageSize = 24,
    this.imageScale = 3,
  }) : activeSymbol = activeSymbol ?? symbol;

  final String label;

  /// SF Symbol, falls kein [image] gesetzt ist.
  final String symbol;
  final String activeSymbol;

  /// Optionales PNG (wird nativ als Template eingefärbt).
  final Uint8List? image;

  /// Kantenlänge von [image] in Punkten.
  final double imageSize;

  /// Pixeldichte, mit der [image] gerastert wurde.
  final double imageScale;

  Map<String, Object?> toMap() => {
    'label': label,
    'symbol': symbol,
    'activeSymbol': activeSymbol,
    if (image != null) 'image': image,
    'imageSize': imageSize,
    'imageScale': imageScale,
  };

  @override
  bool operator ==(Object other) =>
      other is IosGlassTabBarItem &&
      other.label == label &&
      other.symbol == symbol &&
      other.activeSymbol == activeSymbol &&
      identical(other.image, image) &&
      other.imageSize == imageSize &&
      other.imageScale == imageScale;

  @override
  int get hashCode =>
      Object.hash(label, symbol, activeSymbol, image, imageSize, imageScale);
}

/// Native Liquid-Glass-Tab-Bar mit separatem Such-Button (nur iOS 26+).
///
/// Die Darstellung und der Morph in die Suchleiste laufen vollständig nativ
/// (SwiftUI, `ios/Runner/ChronoGlassTabBar.swift`). Flutter hält den Zustand
/// und reicht ihn bei jeder Änderung an die Plattform-Ansicht weiter.
class IosGlassTabBar extends StatefulWidget {
  const IosGlassTabBar({
    required this.items,
    required this.selectedIndex,
    required this.searchActive,
    required this.searchQuery,
    required this.searchFocused,
    required this.onSelect,
    required this.onSearchActivated,
    required this.onSearchDismissed,
    required this.onQueryChanged,
    required this.onFocusChanged,
    required this.onFilterPressed,
    this.searchPlaceholder = 'Suchen',
    this.searchLabel = 'Suchen',
    this.filterLabel = 'Filter',
    super.key,
  });

  /// Höhe der Glas-Kapsel in Punkten.
  static const double barHeight = 62;

  /// Freiraum ober- und unterhalb der Kapsel, damit Schatten und die
  /// interaktive Vergrößerung des Glases nicht abgeschnitten werden.
  static const double verticalBleed = 10;

  /// Gesamthöhe der Plattform-Ansicht.
  static const double viewHeight = barHeight + 2 * verticalBleed;

  final List<IosGlassTabBarItem> items;
  final int selectedIndex;
  final bool searchActive;
  final String searchQuery;
  final bool searchFocused;
  final String searchPlaceholder;
  final String searchLabel;
  final String filterLabel;

  final ValueChanged<int> onSelect;
  final VoidCallback onSearchActivated;
  final VoidCallback onSearchDismissed;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<bool> onFocusChanged;
  final VoidCallback onFilterPressed;

  @override
  State<IosGlassTabBar> createState() => _IosGlassTabBarState();
}

class _IosGlassTabBarState extends State<IosGlassTabBar> {
  static const _viewType = 'chrono/glass_tab_bar';

  MethodChannel? _channel;
  Map<String, Object?>? _lastSent;

  Map<String, Object?> _buildState(BuildContext context) {
    final theme = Theme.of(context);
    return {
      'items': [for (final item in widget.items) item.toMap()],
      'selectedIndex': widget.selectedIndex,
      'searchActive': widget.searchActive,
      'text': widget.searchQuery,
      'placeholder': widget.searchPlaceholder,
      'searchLabel': widget.searchLabel,
      'filterLabel': widget.filterLabel,
      'tint': theme.colorScheme.primary.toARGB32(),
      'isDark': theme.brightness == Brightness.dark,
    };
  }

  void _pushState() {
    final channel = _channel;
    if (channel == null || !mounted) return;
    final next = _buildState(context);
    if (_lastSent != null && _sameState(_lastSent!, next)) return;
    _lastSent = next;
    channel.invokeMethod<void>('update', next);
  }

  bool _sameState(Map<String, Object?> a, Map<String, Object?> b) {
    for (final key in b.keys) {
      if (key == 'items') continue;
      if (a[key] != b[key]) return false;
    }
    final itemsA = a['items']! as List;
    final itemsB = b['items']! as List;
    if (itemsA.length != itemsB.length) return false;
    for (var i = 0; i < itemsA.length; i++) {
      if (!mapEquals(itemsA[i] as Map, itemsB[i] as Map)) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant IosGlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchFocused && !widget.searchFocused) {
      _channel?.invokeMethod<void>('unfocus');
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  /// Native Seite hat lokal schon reagiert (Tab, Morph). Nach dem nächsten
  /// Frame den Flutter-Zustand erneut senden, falls Flutter die Aktion nicht
  /// übernommen hat (z. B. Tab-Wechsel abgelehnt).
  void _resyncAfterFrame() {
    _lastSent = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _pushState());
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _handleCall(MethodCall call) async {
    if (!mounted) return;
    switch (call.method) {
      case 'select' || 'searchActivated' || 'searchDismissed':
        _resyncAfterFrame();
    }
    switch (call.method) {
      case 'select':
        widget.onSelect(call.arguments as int);
      case 'searchActivated':
        widget.onSearchActivated();
      case 'searchDismissed':
        widget.onSearchDismissed();
      case 'textChanged':
        final text = call.arguments as String;
        if (text != widget.searchQuery) widget.onQueryChanged(text);
      case 'focusChanged':
        widget.onFocusChanged(call.arguments as bool);
      case 'filter':
        widget.onFilterPressed();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Nach jedem Build den aktuellen Zustand nativ spiegeln (Theme, Tabs, Suche).
    WidgetsBinding.instance.addPostFrameCallback((_) => _pushState());

    final creationParams = _buildState(context);
    return SizedBox(
      height: IosGlassTabBar.viewHeight,
      child: UiKitView(
        viewType: _viewType,
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
          Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
        },
        onPlatformViewCreated: (id) {
          final channel = MethodChannel('$_viewType/$id');
          channel.setMethodCallHandler(_handleCall);
          _channel = channel;
          _lastSent = creationParams;
          _pushState();
        },
      ),
    );
  }
}
