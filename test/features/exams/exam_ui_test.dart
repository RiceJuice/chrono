import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_subject.dart';
import 'package:chronoapp/features/calendar/presentation/providers/filter/calendar/calendar_filtered_entries_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/exams/presentation/exam_form_sheet.dart';
import 'package:chronoapp/features/exams/presentation/exam_list.dart';
import 'package:chronoapp/features/homework/presentation/providers/homework_providers.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_schedule_source.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:chronoapp/features/settings/data/models/profile_snapshot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const subject = CalendarSubject(
    id: 'physics',
    name: 'Physik',
    defaultColor: Colors.orange,
  );

  for (final brightness in Brightness.values) {
    for (final empty in [true, false]) {
      testWidgets('exam list at large text in $brightness, empty=$empty', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final items = empty
            ? <SchoolAssessment>[]
            : [
                SchoolAssessment(
                  id: 'exam',
                  profileId: 'student',
                  kind: SchoolAssessmentKind.schulaufgabe,
                  subjectId: subject.id,
                  scheduledAt: DateTime(2026, 12, 14, 8),
                  scheduleSource: SchoolAssessmentScheduleSource.customDate,
                  createdAt: DateTime(2026, 12, 10),
                ),
              ];
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              schoolAssessmentsProvider.overrideWith(
                (ref) => Stream.value(items),
              ),
              subjectsListProvider.overrideWith(
                (ref) => Stream.value([subject]),
              ),
              subjectAccentOverridesProvider.overrideWith(
                (ref) => Stream.value({}),
              ),
              canCreateSchoolAssessmentProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: const Scaffold(body: ExamList()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(empty ? 'Noch keine Prüfungen.' : 'Schulaufgabe · Physik'),
          findsOneWidget,
        );
        expect(find.byTooltip('Prüfung löschen'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'native exam form receives current subject, timetable and upper school kinds',
    (tester) async {
      Map<Object?, Object?>? options;
      const channel = MethodChannel('chrono/exam_form');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'present') {
          options = call.arguments as Map<Object?, Object?>;
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final lesson = CalendarEntry(
        id: 'lesson',
        eventName: 'Physik',
        subjectId: subject.id,
        startTime: DateTime(2026, 12, 14, 8),
        endTime: DateTime(2026, 12, 14, 8, 45),
        accentColor: Colors.orange,
        type: CalendarEntryType.lesson,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            canCreateSchoolAssessmentProvider.overrideWithValue(true),
            effectiveSchoolAssessmentProfileIdProvider.overrideWithValue(
              'student',
            ),
            currentSubjectIdProvider.overrideWithValue(subject.id),
            subjectsListProvider.overrideWith((ref) => Stream.value([subject])),
            filteredCalendarAllEntriesProvider.overrideWithValue(
              AsyncData([lesson]),
            ),
            effectiveHomeworkProfileProvider.overrideWithValue(
              const ProfileSnapshot(
                firstName: null,
                lastName: null,
                className: 'Q12',
                schoolTrack: 'ntg',
                voice: null,
                role: 'student',
                choir: null,
                diet: null,
              ),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ExamFormSheet.show(context),
                  child: const Text('Prüfung'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prüfung'));
      await tester.pumpAndSettle();
      expect(options?['currentSubjectId'], subject.id);
      expect(
        options?['tint'],
        ThemeData(
          platform: TargetPlatform.iOS,
        ).colorScheme.secondary.toARGB32(),
      );
      final kinds = (options!['kinds'] as List).cast<Map<Object?, Object?>>();
      expect(
        kinds.map((kind) => kind['label']),
        containsAll(['Stegreifaufgabe', 'Mündliche Note', 'Klausur']),
      );
      expect(
        kinds.map((kind) => kind['label']),
        isNot(contains('Schulaufgabe')),
      );
      final lessons = (options!['lessons'] as List)
          .cast<Map<Object?, Object?>>();
      expect(lessons.single['start'], lesson.startTime.millisecondsSinceEpoch);
      expect(lessons.single['end'], lesson.endTime.millisecondsSinceEpoch);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'calendar duration is exact and can be extended in school-hour steps',
    (tester) async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final start = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 8);
      final lesson = CalendarEntry(
        id: 'lesson',
        eventName: 'Physik',
        subjectId: subject.id,
        startTime: start,
        endTime: start.add(const Duration(minutes: 40)),
        accentColor: Colors.orange,
        type: CalendarEntryType.lesson,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            canCreateSchoolAssessmentProvider.overrideWithValue(true),
            effectiveSchoolAssessmentProfileIdProvider.overrideWithValue(
              'student',
            ),
            currentSubjectIdProvider.overrideWithValue(subject.id),
            subjectsListProvider.overrideWith((ref) => Stream.value([subject])),
            filteredCalendarAllEntriesProvider.overrideWithValue(
              AsyncData([lesson]),
            ),
            effectiveHomeworkProfileProvider.overrideWithValue(null),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ExamFormSheet.show(context),
                  child: const Text('Öffnen'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      final localizations = MaterialLocalizations.of(
        tester.element(find.text('Zeitraum')),
      );
      expect(
        find.text(
          localizations.formatTimeOfDay(const TimeOfDay(hour: 8, minute: 40)),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Eigener Zeitraum'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 Schulstunden (90 Min.)').last);
      await tester.pumpAndSettle();
      expect(
        find.text(
          localizations.formatTimeOfDay(const TimeOfDay(hour: 9, minute: 30)),
        ),
        findsOneWidget,
      );
      // Both precise system time pickers remain reachable after using a preset.
      expect(find.text('Beginn'), findsOneWidget);
      expect(find.text('Ende'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
