import 'package:flutter/foundation.dart';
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

/// Apples native iOS-26-Tab-Bar mit Such-Tab (nur iOS 26+).
///
/// Die Leiste ist ein echter `UITabBarController` mit `UISearchTab`
/// (`ios/Runner/ChronoGlassTabBar.swift`). UIKit zeichnet das Liquid Glass,
/// morpht den Such-Tab in die Suchleiste und hält sie über der Tastatur. Der
/// Controller liegt als native Ebene über der Flutter-Ansicht; dieses Widget
/// hält nur den Platz im Layout frei und spiegelt den Zustand dorthin.
///
/// Die Leiste ist nur sichtbar, solange dieses Widget gebaut, aktiv
/// ([TickerMode]) und seine Route die oberste ist. So verschwindet sie unter
/// Sheets und Vollbild-Routen wie zuvor die Flutter-Leiste.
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
    this.dimmed = false,
    this.searchPlaceholder = 'Suchen',
    this.searchLabel = 'Suchen',
    this.filterLabel = 'Filter',
    super.key,
  });

  /// Höhe der Glas-Kapsel in Punkten.
  static const double barHeight = 62;

  /// Freiraum ober- und unterhalb der Kapsel (Layout-Reserve).
  static const double verticalBleed = 10;

  /// Im Flutter-Layout reservierte Höhe.
  static const double viewHeight = barHeight + 2 * verticalBleed;

  final List<IosGlassTabBarItem> items;
  final int selectedIndex;
  final bool searchActive;
  final String searchQuery;
  final bool searchFocused;

  /// Abgedunkelt und ohne Interaktion, z. B. unter einem Flutter-Overlay.
  final bool dimmed;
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
  static const _channel = MethodChannel('chrono/native_tab_bar');

  /// Nur die zuletzt gebaute Instanz steuert die native Leiste.
  static _IosGlassTabBarState? _owner;

  Map<String, Object?>? _lastSent;
  bool _pushScheduled = false;

  @override
  void initState() {
    super.initState();
    _owner = this;
    _channel.setMethodCallHandler((call) async => _owner?._handleCall(call));
  }

  @override
  void didUpdateWidget(covariant IosGlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchFocused && !widget.searchFocused) {
      _channel.invokeMethod<void>('unfocus');
    }
  }

  @override
  void dispose() {
    if (identical(_owner, this)) {
      _owner = null;
      _channel.setMethodCallHandler(null);
      _channel.invokeMethod<void>('update', {
        ...?_lastSent,
        'visible': false,
      });
    }
    super.dispose();
  }

  bool get _visible {
    final route = ModalRoute.of(context);
    return TickerMode.valuesOf(context).enabled && (route?.isCurrent ?? true);
  }

  Map<String, Object?> _buildState() {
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
      'visible': _visible,
      'dimmed': widget.dimmed,
    };
  }

  void _schedulePush() {
    if (_pushScheduled) return;
    _pushScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pushScheduled = false;
      _pushState();
    });
  }

  void _pushState() {
    if (!mounted || !identical(_owner, this)) return;
    final next = _buildState();
    if (_lastSent != null && _sameState(_lastSent!, next)) return;
    _lastSent = next;
    _channel.invokeMethod<void>('update', next);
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

  /// Die native Seite hat lokal schon reagiert (Tab, Morph). Nach dem nächsten
  /// Frame den Flutter-Zustand erneut senden, falls Flutter die Aktion nicht
  /// übernommen hat (z. B. Tab-Wechsel abgelehnt).
  void _resyncAfterFrame() {
    _lastSent = null;
    _schedulePush();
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
    // Nach jedem Build den aktuellen Zustand nativ spiegeln (Theme, Tabs,
    // Suche, Sichtbarkeit). Die native Leiste selbst zeichnet UIKit.
    _owner = this;
    _schedulePush();
    return const SizedBox(height: IosGlassTabBar.viewHeight);
  }
}
