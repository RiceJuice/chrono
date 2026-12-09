import 'dart:async';

import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Entwurf der neuen Studienzeit im Menü „Studienmodus“.
///
/// Die Auswahl wirkt erst, wenn [apply] aufgerufen wird (Knopf
/// „Übernehmen“). So lässt sich Datum und Uhrzeit in Ruhe einstellen.
class StudyTimeDraft extends ValueNotifier<DateTime> {
  StudyTimeDraft() : super(_currentMinute());

  static DateTime _currentMinute() {
    final now = AppClock.now();
    return DateTime(now.year, now.month, now.day, now.hour, now.minute);
  }

  /// Setzt den Entwurf auf die geltende App-Zeit zurück.
  void resetToAppTime() => value = _currentMinute();

  void setDay(DateTime day) {
    value = DateTime(day.year, day.month, day.day, value.hour, value.minute);
  }

  void setTime(int hour, int minute) {
    value = DateTime(value.year, value.month, value.day, hour, minute);
  }

  /// Stellt die App-Uhr auf den Entwurf.
  Future<void> apply(WidgetRef ref) {
    return ref.read(appClockProvider.notifier).setAppTime(value);
  }
}

const _germanDelegates = <LocalizationsDelegate<Object>>[
  GlobalCupertinoLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];

enum _OpenWheel { none, date, time }

/// Abschnitt „Studienzeit“ im Menü „Studienmodus“.
///
/// Oben steht die geltende App-Zeit (läuft mit) samt Zurücksetzen auf die
/// echte Zeit. Darunter stellt man Datum und Uhrzeit für den [draft] ein;
/// auf iOS klappt dazu ein Rad auf, sonst öffnet sich der Material-Picker.
class StudyTimeSection extends ConsumerStatefulWidget {
  const StudyTimeSection({super.key, required this.draft});

  final StudyTimeDraft draft;

  static const Key dateRowKey = ValueKey<String>('study-time-date-row');
  static const Key timeRowKey = ValueKey<String>('study-time-time-row');
  static const Key dateWheelKey = ValueKey<String>('study-time-date');
  static const Key timeWheelKey = ValueKey<String>('study-time-time');

  @override
  ConsumerState<StudyTimeSection> createState() => _StudyTimeSectionState();
}

class _StudyTimeSectionState extends ConsumerState<StudyTimeSection> {
  static const double _wheelHeight = 180;

  Timer? _ticker;
  var _open = _OpenWheel.none;
  var _wheelGeneration = 0;

  @override
  void initState() {
    super.initState();
    widget.draft.addListener(_onDraftChanged);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant StudyTimeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.draft != widget.draft) {
      oldWidget.draft.removeListener(_onDraftChanged);
      widget.draft.addListener(_onDraftChanged);
    }
  }

  @override
  void dispose() {
    widget.draft.removeListener(_onDraftChanged);
    _ticker?.cancel();
    super.dispose();
  }

  void _onDraftChanged() {
    if (mounted) setState(() {});
  }

  bool get _useCupertino {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  }

  Future<void> _useRealTime() async {
    await ref.read(appClockProvider.notifier).useRealTime();
    if (!mounted) return;
    widget.draft.resetToAppTime();
    setState(() => _wheelGeneration++);
  }

  void _toggle(_OpenWheel wheel) {
    setState(() => _open = _open == wheel ? _OpenWheel.none : wheel);
  }

  Future<void> _onDateTap() async {
    if (_useCupertino) return _toggle(_OpenWheel.date);
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.draft.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
      builder: _germanPicker,
    );
    if (picked != null) widget.draft.setDay(picked);
  }

  Future<void> _onTimeTap() async {
    if (_useCupertino) return _toggle(_OpenWheel.time);
    final draft = widget.draft.value;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: draft.hour, minute: draft.minute),
      builder: (context, child) => _germanPicker(
        context,
        MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      ),
    );
    if (picked != null) widget.draft.setTime(picked.hour, picked.minute);
  }

  static Widget _germanPicker(BuildContext context, Widget? child) {
    return Localizations.override(
      context: context,
      locale: const Locale('de'),
      delegates: _germanDelegates,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSimulated = ref.watch(appClockProvider) != Duration.zero;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final draft = widget.draft.value;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudyCardSurface(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSimulated
                      ? 'Es gilt die Studienzeit'
                      : 'Es gilt die echte Zeit',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: isSimulated
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatStudyTime(AppClock.now()),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (isSimulated)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: _useRealTime,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.restore, size: 18),
                      label: const Text('Echte Zeit'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: AppSpacing.s),
          child: Text('Neue Studienzeit', style: theme.textTheme.titleSmall),
        ),
        StudyCardSurface(
          child: Localizations.override(
            context: context,
            locale: const Locale('de'),
            delegates: _germanDelegates,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PickerRow(
                  key: StudyTimeSection.dateRowKey,
                  label: 'Datum',
                  value: formatStudyDay(draft),
                  selected: _open == _OpenWheel.date,
                  onTap: _onDateTap,
                ),
                if (_open == _OpenWheel.date)
                  SizedBox(
                    key: StudyTimeSection.dateWheelKey,
                    height: _wheelHeight,
                    child: CupertinoDatePicker(
                      key: ValueKey<int>(_wheelGeneration),
                      mode: CupertinoDatePickerMode.date,
                      initialDateTime: draft,
                      minimumYear: 2020,
                      maximumYear: 2035,
                      onDateTimeChanged: widget.draft.setDay,
                    ),
                  ),
                const Divider(height: 1, indent: 16),
                _PickerRow(
                  key: StudyTimeSection.timeRowKey,
                  label: 'Uhrzeit',
                  value: formatStudyClock(draft),
                  selected: _open == _OpenWheel.time,
                  onTap: _onTimeTap,
                ),
                if (_open == _OpenWheel.time)
                  SizedBox(
                    key: StudyTimeSection.timeWheelKey,
                    height: _wheelHeight,
                    child: CupertinoDatePicker(
                      key: ValueKey<int>(_wheelGeneration),
                      mode: CupertinoDatePickerMode.time,
                      use24hFormat: true,
                      initialDateTime: draft,
                      onDateTimeChanged: (value) =>
                          widget.draft.setTime(value.hour, value.minute),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Zeile mit Beschriftung links und Wert rechts, wie in den iOS-Einstellungen.
class _PickerRow extends StatelessWidget {
  const _PickerRow({
    super.key,
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      label: '$label ändern',
      value: value,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Text(label, style: theme.textTheme.bodyLarge),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: selected
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w600 : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gruppierte Fläche für einen Abschnitt im Menü „Studienmodus“.
class StudyCardSurface extends StatelessWidget {
  const StudyCardSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppRadius.l),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

const _weekdayShort = <int, String>{
  DateTime.monday: 'Mo',
  DateTime.tuesday: 'Di',
  DateTime.wednesday: 'Mi',
  DateTime.thursday: 'Do',
  DateTime.friday: 'Fr',
  DateTime.saturday: 'Sa',
  DateTime.sunday: 'So',
};

String _two(int part) => part.toString().padLeft(2, '0');

/// Datum wie „Sa 11.07.2026“.
String formatStudyDay(DateTime value) {
  final local = value.toLocal();
  return '${_weekdayShort[local.weekday]} '
      '${_two(local.day)}.${_two(local.month)}.${local.year}';
}

/// Uhrzeit wie „12:30“.
String formatStudyClock(DateTime value) {
  final local = value.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

/// Zeit wie „Sa 11.07.2026, 12:30:05“.
String formatStudyTime(DateTime value) {
  final local = value.toLocal();
  return '${formatStudyDay(local)}, ${formatStudyClock(local)}:'
      '${_two(local.second)}';
}
