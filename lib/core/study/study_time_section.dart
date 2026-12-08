import 'dart:async';

import 'package:chronoapp/core/time/app_clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abschnitt „Studienzeit“ im Menü „Studienmodus“ (Studienversion R00b).
///
/// Zeigt die geltende App-Zeit (läuft mit), Räder für Datum und Uhrzeit,
/// „Studienzeit setzen“ und „Echte Zeit“. Änderungen wirken sofort und
/// bleiben nach einem Neustart erhalten. Die Zeit wird vor jeder Aufgabe von
/// Hand gesetzt; es gibt keine Voreinstellungen.
class StudyTimeSection extends ConsumerStatefulWidget {
  const StudyTimeSection({super.key});

  static const Key dateWheelKey = ValueKey<String>('study-time-date');
  static const Key timeWheelKey = ValueKey<String>('study-time-time');

  @override
  ConsumerState<StudyTimeSection> createState() => _StudyTimeSectionState();
}

class _StudyTimeSectionState extends ConsumerState<StudyTimeSection> {
  static const double _wheelHeight = 150;

  Timer? _ticker;
  late DateTime _pickedDay;
  late DateTime _pickedTime;
  var _wheelGeneration = 0;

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

  Future<void> _setStudyTime() {
    final chosen = DateTime(
      _pickedDay.year,
      _pickedDay.month,
      _pickedDay.day,
      _pickedTime.hour,
      _pickedTime.minute,
    );
    return ref.read(appClockProvider.notifier).setAppTime(chosen);
  }

  Future<void> _useRealTime() async {
    await ref.read(appClockProvider.notifier).useRealTime();
    if (!mounted) return;
    setState(() {
      _pickFromAppTime();
      _wheelGeneration++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSimulated = ref.watch(appClockProvider) != Duration.zero;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Studienzeit', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          formatStudyTime(AppClock.now()),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          isSimulated ? 'Es gilt die Studienzeit' : 'Es gilt die echte Zeit',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 12),
        Localizations.override(
          context: context,
          locale: const Locale('de'),
          delegates: const [
            GlobalCupertinoLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                key: StudyTimeSection.dateWheelKey,
                height: _wheelHeight,
                child: CupertinoDatePicker(
                  // Neue Generation setzt das Rad nach „Echte Zeit“ zurück.
                  key: ValueKey<int>(_wheelGeneration),
                  mode: CupertinoDatePickerMode.date,
                  initialDateTime: _pickedDay,
                  minimumYear: 2020,
                  maximumYear: 2035,
                  onDateTimeChanged: (value) =>
                      _pickedDay = DateTime(value.year, value.month, value.day),
                ),
              ),
              SizedBox(
                key: StudyTimeSection.timeWheelKey,
                height: _wheelHeight,
                child: CupertinoDatePicker(
                  key: ValueKey<int>(_wheelGeneration),
                  mode: CupertinoDatePickerMode.time,
                  use24hFormat: true,
                  initialDateTime: _pickedTime,
                  onDateTimeChanged: (value) => _pickedTime = value,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _setStudyTime,
          child: const Text('Studienzeit setzen'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: isSimulated ? _useRealTime : null,
          child: const Text('Echte Zeit'),
        ),
      ],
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
