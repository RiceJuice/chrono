import 'package:chronoapp/features/settings/presentation/widgets/school_subject_choice_settings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../domain/preview/calendar_appearance_config.dart';
import '../../../domain/preview/calendar_settings_kind.dart';
import '../../providers/calendar_providers.dart';
import 'calendar_appearance_bottom_sheet.dart';
import 'calendar_settings_filter_widgets.dart';
import 'calendar_view_summary.dart';
import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/features/login/presentation/providers/profile_gate_provider.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_calendar_viewer.dart';
import 'package:chronoapp/features/settings/presentation/helpers/guardian_child_permissions.dart';
import 'package:chronoapp/features/settings/presentation/providers/settings_profile_providers.dart';

import '../event_list/modals/base_bottom_modal.dart';

enum CalendarFilterBottomSheetMode { calendarSettings, searchFilter }

class CalendarFilterBottomSheet extends ConsumerWidget {
  const CalendarFilterBottomSheet({required this.mode, super.key});

  final CalendarFilterBottomSheetMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final isCalendarSettings =
        mode == CalendarFilterBottomSheetMode.calendarSettings;
    final filters = ref.watch(
      isCalendarSettings ? calendarFiltersProvider : searchFiltersProvider,
    );
    final choirOptions = ref.watch(calendarChoirFilterOptionsProvider);
    final voiceOptions = ref.watch(calendarVoiceFilterOptionsProvider);
    final schoolTrackOptions = ref.watch(
      calendarSchoolTrackFilterOptionsProvider,
    );
    final dietOptions = ref.watch(calendarDietFilterOptionsProvider);
    final classOptionsAsync = ref.watch(calendarClassFilterOptionsProvider);
    final classOptions = classOptionsAsync.asData?.value ?? const <String>[];
    final title = isCalendarSettings ? 'Kalender-Ansicht' : 'Suchfilter';
    final calendarFiltersNotifier = ref.read(calendarFiltersProvider.notifier);

    return AppModalSheetChrome(
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            isCalendarSettings ? 24 : 12,
            16,
            20,
          ),
          child: SingleChildScrollView(
            primary: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
                if (isCalendarSettings) ...[
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      'Gilt nur für das, was du gerade siehst. '
                      'Dein Profil bleibt, wie es ist.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Was soll der Kalender zeigen?',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  _CalendarSettingsListSection(
                    filters: filters,
                    onToggleVisibility:
                        calendarFiltersNotifier.setCalendarVisibility,
                    choirOptions: choirOptions,
                    voiceOptions: voiceOptions,
                    classOptions: classOptions,
                    schoolTrackOptions: schoolTrackOptions,
                    dietOptions: dietOptions,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  CalendarFilterChipSection(
                    title: 'Chor',
                    selectedValues: filters.choirs,
                    defaultValues: filters.defaultChoirs,
                    isExplicitSelection: filters.isChoirExplicit,
                    isSearchFilterMode: !isCalendarSettings,
                    options: choirOptions,
                    labelFor: calendarFilterChoirLabel,
                    selectedAccentForOption:
                        calendarFilterChoirChipSelectedAccent,
                    selectedColor: colorScheme.primary,
                    chipBackgroundColor: colorScheme.surfaceContainerHighest,
                    onToggle: (value) {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .toggleChoir(value);
                    },
                    onClear: () {
                      ref.read(searchFiltersProvider.notifier).clearChoirs();
                    },
                  ),
                  const SizedBox(height: 12),
                  CalendarFilterChipSection(
                    title: 'Stimme',
                    selectedValues: filters.voices,
                    defaultValues: filters.defaultVoices,
                    isExplicitSelection: filters.isVoiceExplicit,
                    isSearchFilterMode: !isCalendarSettings,
                    options: voiceOptions,
                    labelFor: calendarFilterVoiceLabel,
                    selectedColor: colorScheme.primary,
                    chipBackgroundColor: colorScheme.surfaceContainerHighest,
                    onToggle: (value) {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .toggleVoice(value);
                    },
                    onClear: () {
                      ref.read(searchFiltersProvider.notifier).clearVoices();
                    },
                  ),
                  const SizedBox(height: 12),
                  CalendarFilterChipSection(
                    title: 'Klasse',
                    selectedValues: filters.classNames,
                    defaultValues: filters.defaultClassNames,
                    isExplicitSelection: filters.isClassNameExplicit,
                    isSearchFilterMode: !isCalendarSettings,
                    options: classOptions,
                    labelFor: calendarFilterClassLabel,
                    selectedColor: colorScheme.primary,
                    chipBackgroundColor: colorScheme.surfaceContainerHighest,
                    onToggle: (value) {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .toggleClassName(value);
                    },
                    onClear: () {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .clearClassNames();
                    },
                  ),
                  const SizedBox(height: 12),
                  CalendarFilterChipSection(
                    title: 'Schulzweig',
                    selectedValues: filters.schoolTracks,
                    defaultValues: filters.defaultSchoolTracks,
                    isExplicitSelection: filters.isSchoolTrackExplicit,
                    isSearchFilterMode: !isCalendarSettings,
                    options: schoolTrackOptions,
                    labelFor: calendarFilterSchoolTrackLabel,
                    selectedColor: colorScheme.primary,
                    chipBackgroundColor: colorScheme.surfaceContainerHighest,
                    onToggle: (value) {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .toggleSchoolTrack(value);
                    },
                    onClear: () {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .clearSchoolTracks();
                    },
                  ),
                  const SizedBox(height: 12),
                  CalendarFilterChipSection(
                    title: 'Ernährung',
                    selectedValues: filters.diets,
                    defaultValues: filters.defaultDiets,
                    isExplicitSelection: filters.isDietExplicit,
                    isSearchFilterMode: !isCalendarSettings,
                    options: dietOptions,
                    labelFor: calendarFilterDietLabel,
                    selectedColor: colorScheme.primary,
                    chipBackgroundColor: colorScheme.surfaceContainerHighest,
                    onToggle: (value) {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .toggleDiet(value);
                    },
                    onClear: () {
                      ref.read(searchFiltersProvider.notifier).clearDiets();
                    },
                  ),
                ],
                const SizedBox(height: 16),
                _FilterActionButtons(
                  resetLabel: isCalendarSettings
                      ? 'Zurück zu meinem Profil'
                      : 'Auf Standardwerte zurücksetzen',
                  isResetEnabled:
                      !isCalendarSettings || calendarViewHasDeviation(filters),
                  onReset: () {
                    if (isCalendarSettings) {
                      ref
                          .read(calendarFiltersProvider.notifier)
                          .resetToDefaults();
                    } else {
                      ref
                          .read(searchFiltersProvider.notifier)
                          .resetToDefaults();
                    }
                  },
                  onDone: () {
                    HapticFeedback.mediumImpact();
                    Navigator.of(context).maybePop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarSettingsListSection extends ConsumerStatefulWidget {
  const _CalendarSettingsListSection({
    required this.filters,
    required this.onToggleVisibility,
    required this.choirOptions,
    required this.voiceOptions,
    required this.classOptions,
    required this.schoolTrackOptions,
    required this.dietOptions,
  });

  final CalendarFiltersState filters;
  final void Function(CalendarVisibility, bool) onToggleVisibility;
  final List<String> choirOptions;
  final List<String> voiceOptions;
  final List<String> classOptions;
  final List<String> schoolTrackOptions;
  final List<String> dietOptions;

  @override
  ConsumerState<_CalendarSettingsListSection> createState() =>
      _CalendarSettingsListSectionState();
}

class _CalendarSettingsListSectionState
    extends ConsumerState<_CalendarSettingsListSection> {
  final Set<CalendarSettingsKind> _expanded = {};
  bool _isAppearanceSheetOpen = false;

  void _toggleExpanded(CalendarSettingsKind kind) {
    AppHaptics.selection();
    setState(() {
      if (_expanded.contains(kind)) {
        _expanded.remove(kind);
      } else {
        _expanded.add(kind);
      }
    });
  }

  Future<void> _openAppearance(CalendarSettingsKind kind) async {
    if (_isAppearanceSheetOpen) return;

    _isAppearanceSheetOpen = true;
    try {
      await AppModalSheet.show<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => CalendarAppearanceBottomSheet(
          config: CalendarAppearanceByKind(kind),
        ),
      );
    } finally {
      _isAppearanceSheetOpen = false;
    }
  }

  /// "Farben anpassen": erst die Art wählen, dann das bestehende
  /// Erscheinungsbild-Fenster öffnen. iOS/macOS nutzen ein Action Sheet,
  /// die übrigen Plattformen ein Material-Bottom-Sheet.
  Future<void> _pickAppearanceKind(List<_CalendarSettingsRowData> rows) async {
    AppHaptics.selection();
    if (rows.length == 1) {
      await _openAppearance(rows.single.settingsKind);
      return;
    }
    final platform = Theme.of(context).platform;
    final useCupertino =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final CalendarSettingsKind? picked;
    if (useCupertino) {
      picked = await showCupertinoModalPopup<CalendarSettingsKind>(
        context: context,
        builder: (popupContext) => CupertinoActionSheet(
          title: const Text('Farben anpassen'),
          actions: [
            for (final row in rows)
              CupertinoActionSheetAction(
                onPressed: () =>
                    Navigator.of(popupContext).pop(row.settingsKind),
                child: Text(row.title),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(popupContext).pop(),
            child: const Text('Abbrechen'),
          ),
        ),
      );
    } else {
      picked = await AppModalSheet.show<CalendarSettingsKind>(
        context: context,
        isScrollControlled: false,
        showDragHandle: true,
        builder: (sheetContext) => AppModalSheetChrome(
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: Text(
                      'Farben anpassen',
                      style: Theme.of(sheetContext).textTheme.titleMedium,
                    ),
                  ),
                  for (final row in rows)
                    ListTile(
                      leading: Icon(row.icon),
                      title: Text(row.title),
                      onTap: () =>
                          Navigator.of(sheetContext).pop(row.settingsKind),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (picked == null || !mounted) return;
    await _openAppearance(picked);
  }

  @override
  Widget build(BuildContext context) {
    final gate = ref.watch(profileGateDataProvider);
    final ownProfile = ref.watch(syncedProfileProvider).asData?.value;
    final isGuardianViewer = isGuardianCalendarViewer(
      gate: gate,
      ownProfile: ownProfile,
    );
    final permissions = ref.watch(activeGuardianChildPermissionsProvider);

    final rows =
        <_CalendarSettingsRowData>[
              _CalendarSettingsRowData(
                title: 'Chor',
                icon: Icons.music_note_outlined,
                isVisible: widget.filters.showChoirCalendar,
                calendarVisibility: CalendarVisibility.choir,
                settingsKind: CalendarSettingsKind.choir,
              ),
              _CalendarSettingsRowData(
                title: 'Speiseplan',
                icon: Icons.restaurant_outlined,
                isVisible: widget.filters.showMealCalendar,
                calendarVisibility: CalendarVisibility.meal,
                settingsKind: CalendarSettingsKind.meal,
              ),
              _CalendarSettingsRowData(
                title: 'Schule',
                icon: Icons.school_outlined,
                isVisible: widget.filters.showSchoolCalendar,
                calendarVisibility: CalendarVisibility.school,
                settingsKind: CalendarSettingsKind.school,
              ),
            ]
            .where(
              (row) => guardianCalendarTypeConfigurable(
                isGuardianViewer: isGuardianViewer,
                permissions: permissions,
                calendar: row.calendarVisibility,
              ),
            )
            .toList(growable: false);

    final notifier = ref.read(calendarFiltersProvider.notifier);
    final filters = ref.watch(calendarFiltersProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          isGuardianViewer
              ? 'Dein Kind hat noch keine Kalender-Bereiche freigegeben.'
              : 'Keine Kalender-Bereiche verfügbar.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }

    final appearanceRows = rows
        .where((row) => row.settingsKind != CalendarSettingsKind.school)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          _CalendarSettingsRow(
            data: rows[index],
            summary: calendarViewAreaSummary(filters, rows[index].settingsKind),
            deviatesFromProfile: calendarViewAreaDeviates(
              filters,
              rows[index].settingsKind,
            ),
            onToggleVisibility: widget.onToggleVisibility,
            isExpanded: _expanded.contains(rows[index].settingsKind),
            onToggleExpand: () => _toggleExpanded(rows[index].settingsKind),
          ),
          AnimatedSize(
            duration:
                kCalendarBottomSheetMotion.duration ??
                const Duration(milliseconds: 300),
            curve: kCalendarBottomSheetMotion.curve ?? Curves.easeInOut,
            reverseDuration: kCalendarBottomSheetMotion.reverseDuration,
            alignment: Alignment.topCenter,
            clipBehavior: Clip.hardEdge,
            child: _expanded.contains(rows[index].settingsKind)
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 8,
                          right: 8,
                          bottom: 4,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ...calendarSettingsFilterSections(
                                  calendarKind: rows[index].settingsKind,
                                  filters: filters,
                                  colorScheme: colorScheme,
                                  choirOptions: widget.choirOptions,
                                  voiceOptions: widget.voiceOptions,
                                  classOptions: widget.classOptions,
                                  schoolTrackOptions: widget.schoolTrackOptions,
                                  dietOptions: widget.dietOptions,
                                  actions:
                                      CalendarFilterSectionActions.fromNotifier(
                                        notifier,
                                      ),
                                  animateChipEntrance: true,
                                  markProfileValues: true,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  kCalendarProfileTagHint,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (rows[index].settingsKind ==
                                    CalendarSettingsKind.school)
                                  const SchoolSubjectChoiceSettings(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          if (index < rows.length - 1) const SizedBox(height: 8),
        ],
        if (appearanceRows.isNotEmpty) ...[
          const SizedBox(height: 16),
          _CalendarAppearanceEntryRow(
            onTap: () => _pickAppearanceKind(appearanceRows),
          ),
        ],
      ],
    );
  }
}

/// Hinweis unter den Chips, was das Schild "Profil" bedeutet.
const String kCalendarProfileTagHint =
    '„Profil“ markiert, was in Dein Chrono gespeichert ist.';

class _CalendarSettingsRowData {
  const _CalendarSettingsRowData({
    required this.title,
    required this.icon,
    required this.isVisible,
    required this.calendarVisibility,
    required this.settingsKind,
  });

  final String title;
  final IconData icon;
  final bool isVisible;
  final CalendarVisibility calendarVisibility;
  final CalendarSettingsKind settingsKind;
}

/// Zusatz an der Zusammenfassung, wenn die Auswahl vom Profil abweicht.
const String kCalendarDeviationSuffix = ' · nicht dein Profil';

/// Signalfarbe für Abweichungen vom Profil (Zeile, Kopf-Symbol, Kalenderzeile).
Color calendarDeviationSignalColor(ColorScheme scheme) => scheme.tertiary;

class _CalendarSettingsRow extends StatelessWidget {
  const _CalendarSettingsRow({
    required this.data,
    required this.summary,
    required this.deviatesFromProfile,
    required this.onToggleVisibility,
    required this.isExpanded,
    required this.onToggleExpand,
  });

  final _CalendarSettingsRowData data;
  final String summary;
  final bool deviatesFromProfile;
  final void Function(CalendarVisibility, bool) onToggleVisibility;
  final bool isExpanded;
  final VoidCallback onToggleExpand;

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(16));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dim = data.isVisible ? 1.0 : AppOpacity.disabled;
    final summaryText = deviatesFromProfile
        ? '$summary$kCalendarDeviationSuffix'
        : summary;
    final summaryColor = deviatesFromProfile
        ? calendarDeviationSignalColor(scheme)
        : scheme.onSurfaceVariant;

    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: _radius,
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              expanded: isExpanded,
              label: '${data.title}, $summaryText',
              hint: isExpanded ? 'Einklappen' : 'Auswahl anzeigen',
              excludeSemantics: true,
              child: InkWell(
                onTap: onToggleExpand,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                    child: Row(
                      children: [
                        Opacity(
                          opacity: dim,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              data.icon,
                              size: 20,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Opacity(
                            opacity: dim,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  data.title,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  summaryText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: summaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          isExpanded ? Icons.expand_less : Icons.expand_more,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 10),
            child: Semantics(
              label: '${data.title} anzeigen',
              child: Switch.adaptive(
                value: data.isVisible,
                onChanged: (value) {
                  AppHaptics.selection();
                  onToggleVisibility(data.calendarVisibility, value);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Zeile "Farben anpassen" unter den Bereichen (ersetzt die Zahnräder).
class _CalendarAppearanceEntryRow extends StatelessWidget {
  const _CalendarAppearanceEntryRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: 'Farben anpassen',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: Icon(
                      Icons.palette_outlined,
                      size: 22,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Farben anpassen',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterActionButtons extends StatelessWidget {
  const _FilterActionButtons({
    required this.resetLabel,
    required this.isResetEnabled,
    required this.onReset,
    required this.onDone,
  });

  final String resetLabel;
  final bool isResetEnabled;
  final VoidCallback onReset;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = theme.elevatedButtonTheme.style!;
    final surfaceHighest = scheme.surfaceContainerHighest;
    final onSurface = scheme.onSurface;
    final resetStyle = base.copyWith(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return surfaceHighest.withValues(alpha: AppOpacity.disabled);
        }
        return surfaceHighest;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return onSurface.withValues(alpha: AppOpacity.disabled);
        }
        return onSurface;
      }),
      iconColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return onSurface.withValues(alpha: AppOpacity.disabled);
        }
        return onSurface;
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return onSurface.withValues(alpha: 0.12);
        }
        if (states.contains(WidgetState.hovered)) {
          return onSurface.withValues(alpha: 0.08);
        }
        if (states.contains(WidgetState.focused)) {
          return onSurface.withValues(alpha: 0.10);
        }
        return null;
      }),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            style: resetStyle,
            onPressed: isResetEnabled ? onReset : null,
            icon: const Icon(Icons.restart_alt),
            label: Text(resetLabel),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 50,
          child: ElevatedButton(onPressed: onDone, child: const Text('Fertig')),
        ),
      ],
    );
  }
}
