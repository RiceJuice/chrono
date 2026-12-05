import 'dart:async';

import 'package:chronoapp/core/time/app_clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Auswahl im Abschnitt „Studienzeit“: eine Studienzeit oder, mit `null`,
/// die echte Zeit.
@immutable
class StudyTimeChoice {
  const StudyTimeChoice.studyTime(DateTime this.appTime);

  const StudyTimeChoice.realTime() : appTime = null;

  /// Gewählte App-Zeit; `null` bedeutet „Echte Zeit“.
  final DateTime? appTime;
}

/// Wendet [choice] auf die zentrale Uhr an.
Future<void> applyStudyTimeChoice(
  AppClockController clock,
  StudyTimeChoice choice,
) {
  final appTime = choice.appTime;
  return appTime == null ? clock.useRealTime() : clock.setAppTime(appTime);
}

enum _OpenWheel { none, date, time }

/// Abschnitt „Studienzeit“ im Menü „Studienmodus“ (Studienversion R00b).
///
/// Zeigt die geltende App-Zeit (läuft mit), je eine Zeile für Datum und
/// Uhrzeit, „Studienzeit setzen“ und „Echte Zeit“. Ein Tap auf Datum oder
/// Uhrzeit klappt das passende Rad auf; es ist immer höchstens ein Rad
/// offen, damit das Menü klein bleibt. Die Zeit wird vor jeder Aufgabe von
/// Hand gesetzt; es gibt keine Voreinstellungen.
///
/// Mit [onChoice] übergibt der Abschnitt die Auswahl (im Menü: schließen,
/// dann anwenden). Ohne [onChoice] wirkt die Auswahl sofort.
class StudyTimeSection extends ConsumerStatefulWidget {
  const StudyTimeSection({super.key, this.onChoice});

  final ValueChanged<StudyTimeChoice>? onChoice;

  static const Key dateFieldKey = ValueKey<String>('study-time-date-field');
  static const Key timeFieldKey = ValueKey<String>('study-time-time-field');
  static const Key dateWheelKey = ValueKey<String>('study-time-date');
  static const Key timeWheelKey = ValueKey<String>('study-time-time');

  @override
  ConsumerState<StudyTimeSection> createState() => _StudyTimeSectionState();
}

class _StudyTimeSectionState extends ConsumerState<StudyTimeSection> {
  static const double _wheelHeight = 180;

  Timer? _ticker;
  late DateTime _pickedDay;
  late DateTime _pickedTime;
  var _openWheel = _OpenWheel.none;

  @override
  void initState() {
    super.initState();
    _pickFromAppTime();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _pickFromAppTime() {
    final now = AppClock.now();
    _pickedDay = DateTime(now.year, now.month, now.day);
    _pickedTime = DateTime(now.year, now.month, now.day, now.hour, now.minute);
  }

  void _toggle(_OpenWheel wheel) {
    setState(() => _openWheel = _openWheel == wheel ? _OpenWheel.none : wheel);
  }

  Future<void> _submit(StudyTimeChoice choice) async {
    final onChoice = widget.onChoice;
    if (onChoice != null) {
      onChoice(choice);
      return;
    }
    await applyStudyTimeChoice(ref.read(appClockProvider.notifier), choice);
    if (!mounted) return;
    setState(() {
      _openWheel = _OpenWheel.none;
      if (choice.appTime == null) _pickFromAppTime();
    });
  }

  void _setStudyTime() {
    _submit(
      StudyTimeChoice.studyTime(
        DateTime(
          _pickedDay.year,
          _pickedDay.month,
          _pickedDay.day,
          _pickedTime.hour,
          _pickedTime.minute,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSimulated = ref.watch(appClockProvider) != Duration.zero;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    const tabular = [FontFeature.tabularFigures()];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Studienzeit', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          formatStudyTime(AppClock.now()),
          style: theme.textTheme.titleLarge?.copyWith(fontFeatures: tabular),
        ),
        Text(
          isSimulated ? 'Es gilt die Studienzeit' : 'Es gilt die echte Zeit',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 8),
        _StudyTimeField(
          key: StudyTimeSection.dateFieldKey,
          label: 'Datum',
          value: formatStudyDay(_pickedDay),
          isOpen: _openWheel == _OpenWheel.date,
          onTap: () => _toggle(_OpenWheel.date),
        ),
        _StudyTimeField(
          key: StudyTimeSection.timeFieldKey,
          label: 'Uhrzeit',
          value: formatStudyClock(_pickedTime),
          isOpen: _openWheel == _OpenWheel.time,
          onTap: () => _toggle(_OpenWheel.time),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _buildOpenWheel(context),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _setStudyTime,
                child: const Text('Studienzeit setzen'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: isSimulated
                    ? () => _submit(const StudyTimeChoice.realTime())
                    : null,
                child: const Text('Echte Zeit'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOpenWheel(BuildContext context) {
    final Widget picker;
    switch (_openWheel) {
      case _OpenWheel.none:
        return const SizedBox(width: double.infinity);
      case _OpenWheel.date:
        picker = SizedBox(
          key: StudyTimeSection.dateWheelKey,
          height: _wheelHeight,
          child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.date,
            initialDateTime: _pickedDay,
            minimumYear: 2020,
            maximumYear: 2035,
            onDateTimeChanged: (value) => setState(
              () => _pickedDay = DateTime(value.year, value.month, value.day),
            ),
          ),
        );
      case _OpenWheel.time:
        picker = SizedBox(
          key: StudyTimeSection.timeWheelKey,
          height: _wheelHeight,
          child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.time,
            use24hFormat: true,
            initialDateTime: _pickedTime,
            onDateTimeChanged: (value) => setState(() => _pickedTime = value),
          ),
        );
    }
    return Localizations.override(
      context: context,
      locale: const Locale('de'),
      delegates: const [
        GlobalCupertinoLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      child: picker,
    );
  }
}

/// Zeile „Datum“ oder „Uhrzeit“ mit dem gewählten Wert; ein Tap klappt das
/// Rad auf oder zu.
class _StudyTimeField extends StatelessWidget {
  const _StudyTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.isOpen,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      expanded: isOpen,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isOpen
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    value,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: isOpen
                          ? scheme.onPrimaryContainer
                          : scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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

/// Zeit wie „Sa 11.07.2026, 12:30:05“.
String formatStudyTime(DateTime value) {
  String two(int part) => part.toString().padLeft(2, '0');
  final local = value.toLocal();
  return '${_weekdayShort[local.weekday]} '
      '${two(local.day)}.${two(local.month)}.${local.year}, '
      '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}

/// Tag wie „Sa 11.07.2026“.
String formatStudyDay(DateTime value) {
  String two(int part) => part.toString().padLeft(2, '0');
  return '${_weekdayShort[value.weekday]} '
      '${two(value.day)}.${two(value.month)}.${value.year}';
}

/// Uhrzeit wie „12:30“.
String formatStudyClock(DateTime value) {
  String two(int part) => part.toString().padLeft(2, '0');
  return '${two(value.hour)}:${two(value.minute)}';
}
