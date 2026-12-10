import 'dart:async';
import 'package:chronoapp/features/exams/domain/exam_period.dart';

import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/filter/calendar/calendar_filtered_entries_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:chronoapp/features/homework/presentation/providers/homework_providers.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_form_shell.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract final class ExamFormSheet {
  static const _channel = MethodChannel('chrono/exam_form');
  static bool _presenting = false;

  static Future<void> show(
    BuildContext context, {
    SchoolAssessment? exam,
  }) async {
    if (_presenting || AppModalSheetTracker.depth.value > 0) return;
    final container = ProviderScope.containerOf(context, listen: false);
    if (!container.read(canCreateSchoolAssessmentProvider)) return;
    _presenting = true;
    try {
      final platform = Theme.of(context).platform;
      if (!kIsWeb &&
          (platform == TargetPlatform.iOS ||
              platform == TargetPlatform.macOS)) {
        if (await _native(context, container, exam) || !context.mounted) return;
      }
      if (!context.mounted) return;
      await AppModalSheet.show<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _ExamForm(exam: exam),
      );
    } finally {
      _presenting = false;
    }
  }

  static Future<bool> _native(
    BuildContext context,
    ProviderContainer container,
    SchoolAssessment? exam,
  ) async {
    final profileId = container.read(
      effectiveSchoolAssessmentProfileIdProvider,
    );
    var saving = false;
    var saved = false;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'save') throw MissingPluginException();
      if (!context.mounted ||
          saving ||
          saved ||
          !container.read(canCreateSchoolAssessmentProvider) ||
          profileId == null ||
          container.read(effectiveSchoolAssessmentProfileIdProvider) !=
              profileId) {
        return 'Prüfung konnte nicht gespeichert werden.';
      }
      final args = Map<String, Object?>.from(call.arguments as Map);
      final subject = args['subjectId'] as String?;
      final index = args['kind'] as int?;
      final start = args['start'] as int?;
      final end = args['end'] as int?;
      if (subject == null ||
          subject.isEmpty ||
          index == null ||
          index < 0 ||
          index >= SchoolAssessmentKind.values.length ||
          start == null ||
          end == null ||
          end <= start) {
        return 'Bitte wähle Fach, Prüfungsart und einen gültigen Zeitraum.';
      }
      saving = true;
      try {
        await _save(
          container,
          exam,
          subject,
          SchoolAssessmentKind.values[index],
          DateTime.fromMillisecondsSinceEpoch(start),
          DateTime.fromMillisecondsSinceEpoch(end),
        );
        saved = true;
        return null;
      } catch (_) {
        return 'Prüfung konnte nicht gespeichert werden.';
      } finally {
        saving = false;
      }
    });
    final subscription = container.listen(_examOptionsProvider, (_, options) {
      unawaited(
        _channel
            .invokeMethod<void>('update', options)
            .catchError((Object _) {}),
      );
    });
    AppModalSheetTracker.retainMainNavigationHidden();
    try {
      await _channel.invokeMethod<void>('present', {
        ...container.read(_examOptionsProvider),
        'tint': homeworkTintColor(context).toARGB32(),
        'isDark': Theme.of(context).brightness == Brightness.dark,
        if (exam != null)
          'exam': {
            'subjectId': exam.subjectId,
            'kind': exam.kind.index,
            'kindLabel': exam.kind.label,
            'start': exam.startTime.millisecondsSinceEpoch,
            'end': exam.endTime.millisecondsSinceEpoch,
          },
      });
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } finally {
      subscription.close();
      _channel.setMethodCallHandler(null);
      AppModalSheetTracker.releaseMainNavigationHidden();
    }
  }
}

Future<void> _save(
  ProviderContainer container,
  SchoolAssessment? exam,
  String subject,
  SchoolAssessmentKind kind,
  DateTime start,
  DateTime end,
) async {
  final repository = container.read(schoolAssessmentActionsProvider);
  if (exam == null) {
    await repository.createExam(
      subjectId: subject,
      kind: kind,
      startTime: start,
      endTime: end,
    );
  } else {
    await repository.update(
      exam.copyWith(
        subjectId: subject,
        kind: kind,
        startTime: start,
        endTime: end,
      ),
    );
  }
}

final _examOptionsProvider = Provider<Map<String, Object?>>((ref) {
  final subjects = ref.watch(subjectsListProvider);
  final entries = ref.watch(filteredCalendarAllEntriesProvider);
  final current = ref.watch(currentSubjectIdProvider);
  final profile = ref.watch(effectiveHomeworkProfileProvider);
  final grade = int.tryParse(
    RegExp(r'\d+').firstMatch(profile?.className ?? '')?.group(0) ?? '',
  );
  final upper = grade != null && grade >= 12;
  return {
    'subjectsLoading': subjects.isLoading,
    'subjectsFailed': subjects.hasError,
    'currentSubjectId': current,
    'subjects': [
      for (final subject in subjects.asData?.value ?? [])
        {'id': subject.id, 'name': subject.name},
    ],
    'kinds': [
      for (final kind in SchoolAssessmentKind.values)
        if (kind != SchoolAssessmentKind.referat &&
            kind !=
                (upper
                    ? SchoolAssessmentKind.schulaufgabe
                    : SchoolAssessmentKind.klausur))
          {'id': kind.index, 'label': kind.label},
    ],
    'lessons': [
      for (final entry in entries.asData?.value ?? <CalendarEntry>[])
        if (entry.type == CalendarEntryType.lesson && entry.subjectId != null)
          {
            'subjectId': entry.subjectId,
            'start': entry.startTime.millisecondsSinceEpoch,
            'end': entry.endTime.millisecondsSinceEpoch,
          },
    ],
  };
});

class _ExamForm extends ConsumerStatefulWidget {
  const _ExamForm({this.exam});
  final SchoolAssessment? exam;
  @override
  ConsumerState<_ExamForm> createState() => _ExamFormState();
}

class _ExamFormState extends ConsumerState<_ExamForm> {
  String? _subject;
  SchoolAssessmentKind _kind = SchoolAssessmentKind.stegreifaufgabe;
  late DateTime _start;
  late DateTime _end;
  late String? _profileId;
  bool _saving = false;
  bool _subjectChosen = false;
  bool _periodChosen = false;
  bool _customPeriod = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final exam = widget.exam;
    _subject = exam?.subjectId ?? ref.read(currentSubjectIdProvider);
    _kind = exam?.kind ?? SchoolAssessmentKind.stegreifaufgabe;
    _start = exam?.startTime ?? DateTime.now();
    _end = exam?.endTime ?? _start.add(const Duration(minutes: 45));
    _profileId = ref.read(effectiveSchoolAssessmentProfileIdProvider);
    if (exam == null) _applyLesson();
  }

  void _applyLesson({DateTime? day}) {
    final entries = ref.read(filteredCalendarAllEntriesProvider).asData?.value;
    final period = suggestExamPeriod(
      entries: entries ?? [],
      subjectId: _subject,
      current: (start: _start, end: _end),
      day: day,
    );
    _start = period.start;
    _end = period.end;
    _customPeriod = false;
  }

  Future<void> _date() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 6),
    );
    if (day == null || !mounted) return;
    setState(() {
      _periodChosen = true;
      _applyLesson(day: day);
    });
  }

  Future<void> _time(bool start) async {
    final value = start ? _start : _end;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(value),
    );
    if (time == null || !mounted) return;
    setState(() {
      _periodChosen = true;
      _customPeriod = true;
      final date = DateTime(
        _start.year,
        _start.month,
        _start.day,
        time.hour,
        time.minute,
      );
      if (start) {
        final duration = _end.difference(_start);
        _start = date;
        _end = date.add(duration);
      } else {
        _end = date;
      }
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (_subject == null || !_end.isAfter(_start)) {
      setState(() => _error = 'Bitte wähle Fach und einen gültigen Zeitraum.');
      return;
    }
    if (_profileId == null ||
        !ref.read(canCreateSchoolAssessmentProvider) ||
        _profileId != ref.read(effectiveSchoolAssessmentProfileIdProvider)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _save(
        ProviderScope.containerOf(context, listen: false),
        widget.exam,
        _subject!,
        _kind,
        _start,
        _end,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Prüfung konnte nicht gespeichert werden.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentSubjectIdProvider, (_, subject) {
      if (_subjectChosen ||
          widget.exam != null ||
          _subject != null ||
          subject == null) {
        return;
      }
      setState(() {
        _subject = subject;
        if (!_periodChosen) _applyLesson();
      });
    });
    ref.listen(filteredCalendarAllEntriesProvider, (_, entries) {
      if (widget.exam != null || _periodChosen || !entries.hasValue) return;
      setState(() => _applyLesson());
    });
    final options = ref.watch(_examOptionsProvider);
    final subjects = ref.watch(subjectsListProvider);
    final kinds = (options['kinds']! as List<Map<String, Object>>);
    final scheme = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.exam == null ? 'Neue Prüfung' : 'Prüfung bearbeiten',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            if (subjects.isLoading) const LinearProgressIndicator(),
            if (subjects.hasError)
              const Text('Fächer konnten nicht geladen werden.'),
            DropdownButtonFormField<String>(
              initialValue:
                  subjects.asData?.value.any((s) => s.id == _subject) == true
                  ? _subject
                  : null,
              decoration: const InputDecoration(labelText: 'Fach'),
              isExpanded: true,
              items: [
                for (final subject in subjects.asData?.value ?? [])
                  DropdownMenuItem(
                    value: subject.id,
                    child: Text(subject.name),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() {
                      _subjectChosen = true;
                      _subject = value;
                      _applyLesson(day: _start);
                    }),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<SchoolAssessmentKind>(
              initialValue: _kind,
              decoration: const InputDecoration(labelText: 'Prüfungsart'),
              isExpanded: true,
              items: [
                for (final kind in SchoolAssessmentKind.values)
                  if (kinds.any((k) => k['id'] == kind.index) || kind == _kind)
                    DropdownMenuItem(value: kind, child: Text(kind.label)),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _kind = value!),
            ),
            ListTile(
              title: const Text('Datum'),
              subtitle: Text(localizations.formatFullDate(_start)),
              onTap: _saving ? null : _date,
            ),
            DropdownButtonFormField<int>(
              key: ValueKey(('duration', _start, _end)),
              initialValue: _customPeriod
                  ? 0
                  : examSchoolHours((start: _start, end: _end)),
              decoration: const InputDecoration(labelText: 'Zeitraum'),
              isExpanded: true,
              items: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Eigener Zeitraum'),
                ),
                for (var hours = 1; hours <= 8; hours++)
                  DropdownMenuItem(
                    value: hours,
                    child: Text(
                      '$hours ${hours == 1 ? 'Schulstunde' : 'Schulstunden'} (${hours * 45} Min.)',
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (hours) {
                      if (hours == null) return;
                      setState(() {
                        _periodChosen = true;
                        _customPeriod = hours == 0;
                        if (hours != 0) {
                          _end = examPeriodForSchoolHours(_start, hours).end;
                        }
                      });
                    },
            ),
            ListTile(
              title: const Text('Beginn'),
              subtitle: Text(
                localizations.formatTimeOfDay(TimeOfDay.fromDateTime(_start)),
              ),
              onTap: _saving ? null : () => _time(true),
            ),
            ListTile(
              title: const Text('Ende'),
              subtitle: Text(
                localizations.formatTimeOfDay(TimeOfDay.fromDateTime(_end)),
              ),
              onTap: _saving ? null : () => _time(false),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: scheme.error)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Wird gespeichert …' : 'Speichern'),
            ),
            TextButton(
              onPressed: _saving ? null : () => Navigator.pop(context),
              child: const Text('Abbrechen'),
            ),
          ],
        ),
      ),
    );
  }
}
