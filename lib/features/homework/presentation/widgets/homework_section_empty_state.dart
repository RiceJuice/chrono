import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/main_shell_scaffold.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Leerer Zustand der Abschnitte Hausaufgaben und Prüfungen im Aufgaben-Tab.
///
/// Beide Abschnitte teilen Typografie, Abstände und den blauen
/// Liquid-Glass-Plus-Button; nur die Texte unterscheiden sich.
class HomeworkSectionEmptyState extends ConsumerWidget {
  const HomeworkSectionEmptyState({
    super.key,
    required this.title,
    required this.message,
    required this.createTooltip,
    required this.onCreate,
  });

  final String title;
  final String message;
  final String createTooltip;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const accent = Color(0xFF0B4AA5);
    final useNativeGlass =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS) &&
        PlatformVersion.shouldUseNativeGlass;
    // Der native Glass-Button ist eine Platform View und scheint sonst durch
    // das Such-Overlay der Shell. Solange es sichtbar ist, bleibt er gemountet
    // (kein erneutes Laden beim Schließen), wird aber nicht gezeichnet.
    final searchOverlayVisible = ref.watch(
      mainShellSearchOverlayVisibleProvider,
    );
    final flutterButton = IconButton.filled(
      tooltip: createTooltip,
      enableFeedback: false,
      style: IconButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: Color(0x26FFFFFF))),
      ),
      onPressed: onCreate,
      icon: const Icon(CupertinoIcons.plus, size: 27),
    );

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (onCreate != null) ...[
              const SizedBox(height: AppSpacing.s),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox.square(
                dimension: 64,
                child: useNativeGlass
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          if (searchOverlayVisible) flutterButton,
                          Visibility(
                            visible: !searchOverlayVisible,
                            maintainState: true,
                            maintainAnimation: true,
                            maintainSize: true,
                            child: Tooltip(
                              message: createTooltip,
                              child: CNButton.icon(
                                icon: const CNSymbol(
                                  'plus',
                                  size: 27,
                                  color: Colors.white,
                                ),
                                tint: accent,
                                onPressed: onCreate,
                                config: const CNButtonConfig(
                                  style: CNButtonStyle.prominentGlass,
                                  width: 64,
                                  minHeight: 64,
                                  borderRadius: 32,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : flutterButton,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
