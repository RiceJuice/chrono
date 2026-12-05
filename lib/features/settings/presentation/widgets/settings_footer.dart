import 'package:chronoapp/core/study/study_mode_sheet.dart';
import 'package:chronoapp/features/settings/presentation/helpers/settings_app_metadata.dart';
import 'package:chronoapp/features/settings/presentation/widgets/settings_tuning_fork_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SettingsFooter extends ConsumerStatefulWidget {
  const SettingsFooter({super.key});

  @override
  ConsumerState<SettingsFooter> createState() => _SettingsFooterState();
}

class _SettingsFooterState extends ConsumerState<SettingsFooter> {
  /// Studienmodus: drei schnelle Taps auf die Version öffnen das Menü.
  static const _studyTapCount = 3;
  static const _studyTapWindow = Duration(milliseconds: 1200);
  final List<DateTime> _versionTaps = [];

  void _onVersionTap() {
    final now = DateTime.now();
    _versionTaps
      ..add(now)
      ..removeWhere((tap) => now.difference(tap) > _studyTapWindow);
    if (_versionTaps.length >= _studyTapCount) {
      _versionTaps.clear();
      showStudyModeSheet(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final metadata = ref.watch(settingsAppMetadataProvider);
    final scheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _onVersionTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Center(
                child: Text(
                  metadata.maybeWhen(
                    data: (data) => data.versionLabel,
                    orElse: () => 'Version wird geladen',
                  ),
                  style: textStyle,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Impressum',
            style: textStyle?.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Alexander Ottmann, '
            'Frederick Seubert',
            style: textStyle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          const SettingsTuningForkButton(),
        ],
      ),
    );
  }
}
