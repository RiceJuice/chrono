import 'package:cupertino_native_better/cupertino_native_better.dart'
    show
        CNGlassEffectShape,
        LiquidGlassConfig,
        LiquidGlassContainer,
        PlatformVersion;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';

/// Ob die Stimmgabel natives Liquid Glass von Apple nutzen kann
/// (iOS 26 und macOS 26 oder neuer). Sonst zeigen die Bedienelemente ihre
/// Material-Fassung.
bool get tuningUsesNativeGlass =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) &&
    PlatformVersion.shouldUseNativeGlass;

/// Ob iOS selbst Version 26 oder neuer meldet. Ergänzt
/// [PlatformVersion.isIOS26OrLater], falls der formatierte Versionsstring der
/// Bibliothek abweicht.
final Future<bool> tuningIosSupportsNativeGlass = _checkNativeIosVersion();

Future<bool> _checkNativeIosVersion() async {
  try {
    final major = await const MethodChannel(
      'cupertino_native',
    ).invokeMethod<int>('getMajorOSVersion');
    return major != null && major >= 26;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// Dekorative Glasfläche hinter der Frequenzanzeige und der Tonwahl.
class TuningGlassSurface extends StatelessWidget {
  const TuningGlassSurface({
    super.key,
    required this.fallback,
    this.circular = false,
  });

  final BoxDecoration fallback;
  final bool circular;

  static const _viewType = 'CupertinoNativeLiquidGlassContainer';

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: _buildSurface(context));

  Widget _buildSurface(BuildContext context) {
    final material = DecoratedBox(decoration: fallback);
    if (kIsWeb) return material;

    final platform = defaultTargetPlatform;
    final isIos = platform == TargetPlatform.iOS;
    final shape = circular
        ? CNGlassEffectShape.circle
        : CNGlassEffectShape.capsule;
    final supportsNativeGlass = switch (platform) {
      TargetPlatform.iOS => PlatformVersion.isIOS26OrLater,
      TargetPlatform.macOS => PlatformVersion.isMacOS26OrLater,
      _ => false,
    };
    if (supportsNativeGlass) {
      return LiquidGlassContainer(
        config: LiquidGlassConfig(shape: shape),
        child: const SizedBox.expand(),
      );
    }
    if (!isIos) return material;

    // Falls der formatierte Versionsstring der Bibliothek abweicht,
    // entscheidet die direkt von iOS gemeldete Versionsnummer.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FutureBuilder<bool>(
      future: tuningIosSupportsNativeGlass,
      builder: (context, support) => support.data == true
          ? UiKitView(
              key: ValueKey((shape, isDark)),
              viewType: _viewType,
              hitTestBehavior: PlatformViewHitTestBehavior.transparent,
              creationParamsCodec: const StandardMessageCodec(),
              creationParams: {'shape': shape.name, 'isDark': isDark},
            )
          : material,
    );
  }
}
