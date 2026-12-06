import 'package:cupertino_native_better/cupertino_native_better.dart'
    show
        CNGlassEffectShape,
        LiquidGlassConfig,
        LiquidGlassContainer,
        PlatformVersion;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Dekorative Glasfläche hinter der Frequenzanzeige und der Tonwahl.
class TuningGlassSurface extends StatelessWidget {
  const TuningGlassSurface({
    super.key,
    required this.fallback,
    this.circular = false,
  });

  final BoxDecoration fallback;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final isApple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    return IgnorePointer(
      child: !kIsWeb && isApple && PlatformVersion.shouldUseNativeGlass
          ? LiquidGlassContainer(
              config: LiquidGlassConfig(
                shape: circular
                    ? CNGlassEffectShape.circle
                    : CNGlassEffectShape.capsule,
              ),
              child: const SizedBox.expand(),
            )
          : DecoratedBox(decoration: fallback),
    );
  }
}
