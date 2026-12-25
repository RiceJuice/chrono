import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_time_rows.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_accent_overrides_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/event_schedules_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/lesson_weekdays_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/text_content.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_expandable_text.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_schedule_section.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/event_bottom_modal_typography.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/domain/school_assessment_lesson_lookup.dart';
import 'package:chronoapp/features/school_assessments/presentation/providers/school_assessment_providers.dart';
import 'package:chronoapp/features/homework/presentation/widgets/homework_lesson_pending_hint.dart';
import 'package:chronoapp/features/calendar/presentation/theme/calendar_presentation_theme.dart';
import 'package:chronoapp/features/calendar/domain/schedule_day_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum BottomModalTextLayout { standard, event }

/// Welcher Abschnitt des Event-Textblocks gerendert wird (Sliver-Layout).
enum BottomModalEventTextPart {
  /// Titel, Beschreibung, Eckdaten, Notiz — wie bisher.
  full,

  /// Nur Event-Titel (sticky).
  titleOnly,

  /// Beschreibung, Eckdaten, Notiz — scrollt zwischen Titel und Ablauf.
  detailsOnly,
}

class BottomModalText extends ConsumerWidget {
  const BottomModalText({
    super.key,
    required this.entry,
    this.titleStyle,
    this.layout = BottomModalTextLayout.standard,
    this.includeScheduleSection = true,
    this.eventPart = BottomModalEventTextPart.full,
    this.titleSuffix,
    this.dayHeader,
  });

  final CalendarEntry entry;
  final TextStyle? titleStyle;

  /// Datum und Zeit eines gewählten Reisetags statt der Gesamtspanne.
  final ScheduleDayHeader? dayHeader;

  /// Optionales Element hinter dem Titel (nur Standard-Layout).
  final Widget? titleSuffix;
  final BottomModalTextLayout layout;
  final bool includeScheduleSection;
  final BottomModalEventTextPart eventPart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEventLayout = layout == BottomModalTextLayout.event;

    if (isEventLayout) {
      return _EventBottomModalTextContent(
        entry: entry,
        titleStyle: titleStyle,
        includeScheduleSection: includeScheduleSection,
        part: eventPart,
        dayHeader: dayHeader,
      );
    }

    return _StandardBottomModalTextContent(
      entry: entry,
      titleStyle: titleStyle,
      titleSuffix: titleSuffix,
    );
  }
}

class _EventBottomModalTextContent extends ConsumerWidget {
  const _EventBottomModalTextContent({
    required this.entry,
    this.titleStyle,
    this.includeScheduleSection = true,
    this.part = BottomModalEventTextPart.full,
    this.dayHeader,
  });

  final CalendarEntry entry;
  final TextStyle? titleStyle;
  final bool includeScheduleSection;
  final BottomModalEventTextPart part;
  final ScheduleDayHeader? dayHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final descriptionText = entry.displayDescription;
    final noteText = entry.displayNote;
    final locationText = (entry.location ?? '').trim();
    final schedulesAsync = ref.watch(eventSchedulesForEntryProvider(entry.id));

    if (part == BottomModalEventTextPart.titleOnly) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          EventBottomModalTypography.contentHorizontal,
          EventBottomModalTypography.contentTop,
          EventBottomModalTypography.contentHorizontal,
          0,
        ),
        child: Text(
          entry.eventName,
          semanticsLabel: CalendarPresentationTheme.cancelledTitleSemantics(
            entry.eventName,
            isCancelled: entry.isCancelled,
          ),
          style: _titleStyleFor(
            context,
            entry,
            titleStyle ?? theme.textTheme.titleLarge,
          ),
        ),
      );
    }

    final detailsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (descriptionText.isNotEmpty) ...[
          const SizedBox(height: EventBottomModalTypography.gapAfterTitle),
          BottomModalExpandableTextSection(
            text: descriptionText,
            bodyStyle: EventBottomModalTypography.eventSubtitle(scheme),
          ),
        ],
        const SizedBox(height: EventBottomModalTypography.gapSection),
        _EventInlineInfoSection(
          startTime: entry.startTime,
          endTime: entry.endTime,
          location: locationText,
          dayHeader: dayHeader,
        ),
        if (noteText.isNotEmpty) ...[
          const SizedBox(height: EventBottomModalTypography.gapSection),
          BottomModalExpandableTextSection(
            label: 'NOTIZ',
            text: noteText,
            labelStyle: EventBottomModalTypography.sectionLabelStyle(scheme),
            bodyStyle: EventBottomModalTypography.bodyStyle(scheme),
            labelGap: EventBottomModalTypography.gapLabelBody,
          ),
        ],
        if (part == BottomModalEventTextPart.detailsOnly)
          const SizedBox(height: EventBottomModalTypography.gapSection),
      ],
    );

    if (part == BottomModalEventTextPart.detailsOnly) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: EventBottomModalTypography.contentHorizontal,
        ),
        child: detailsColumn,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        EventBottomModalTypography.contentHorizontal,
        EventBottomModalTypography.contentTop,
        EventBottomModalTypography.contentHorizontal,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            entry.eventName,
            semanticsLabel: CalendarPresentationTheme.cancelledTitleSemantics(
              entry.eventName,
              isCancelled: entry.isCancelled,
            ),
            style: _titleStyleFor(
              context,
              entry,
              titleStyle ?? theme.textTheme.titleLarge,
            ),
          ),
          detailsColumn,
          if (includeScheduleSection)
            schedulesAsync.when(
              data: (schedules) {
                if (schedules.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(
                    top: EventBottomModalTypography.gapSection,
                  ),
                  child: BottomModalScheduleSection(
                    schedules: schedules,
                    eventLayout: true,
                  ),
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.only(
                  top: EventBottomModalTypography.gapSection,
                ),
                child: SizedBox(
                  height: 40,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ),
              error: (_, _) => const SizedBox.shrink(),
            ),
          if (includeScheduleSection)
            const SizedBox(height: EventBottomModalTypography.contentBottom)
          else
            const SizedBox(height: AppSpacing.s),
        ],
      ),
    );
  }
}

class _EventInlineInfoSection extends StatelessWidget {
  const _EventInlineInfoSection({
    required this.startTime,
    required this.endTime,
    required this.location,
    this.dayHeader,
  });

  final DateTime startTime;
  final DateTime endTime;
  final String location;
  final ScheduleDayHeader? dayHeader;

  String _formatDate() {
    if (AppDateTime.isSameLocalDay(startTime, endTime)) {
      return AppDateTime.formatLocalFullWeekdayDate(startTime);
    }

    return '${AppDateTime.formatLocalFullWeekdayDate(startTime)} – '
        '${AppDateTime.formatLocalFullWeekdayDate(endTime)}';
  }

  String _formatTimeRange() {
    final local = startTime.toLocal();
    final hasClock =
        !(local.hour == 0 && local.minute == 0 && local.second == 0);
    return calendarTimeRangeText(
      start: startTime,
      end: endTime,
      hasClockTime: hasClock,
      suffix: ' Uhr',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textStyle = EventBottomModalTypography.inlineInfoStyle(scheme);
    final iconColor = scheme.onSurfaceVariant.withValues(alpha: 0.6);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _EventInlineInfoRow(
          icon: Icons.calendar_today_rounded,
          text: dayHeader?.dateText ?? _formatDate(),
          textStyle: textStyle,
          iconColor: iconColor,
        ),
        const SizedBox(height: EventBottomModalTypography.gapInlineInfoRows),
        _EventInlineInfoRow(
          icon: Icons.schedule_rounded,
          text: dayHeader?.timeText ?? _formatTimeRange(),
          textStyle: textStyle,
          iconColor: iconColor,
        ),
        if (dayHeader != null) ...[
          const SizedBox(height: EventBottomModalTypography.gapInlineInfoRows),
          Padding(
            padding: const EdgeInsets.only(
              left:
                  EventBottomModalTypography.inlineInfoIconSize +
                  EventBottomModalTypography.inlineInfoIconGap,
            ),
            child: Text(
              dayHeader!.rangeText,
              style: textStyle.copyWith(
                fontSize: (textStyle.fontSize ?? 15) - 2,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        if (location.isNotEmpty) ...[
          const SizedBox(height: EventBottomModalTypography.gapInlineInfoRows),
          _EventInlineInfoRow(
            icon: Icons.place_outlined,
            text: location,
            textStyle: textStyle,
            iconColor: iconColor,
          ),
        ],
      ],
    );
  }
}

class _EventInlineInfoRow extends StatelessWidget {
  const _EventInlineInfoRow({
    required this.icon,
    required this.text,
    required this.textStyle,
    required this.iconColor,
  });

  final IconData icon;
  final String text;
  final TextStyle textStyle;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            icon,
            size: EventBottomModalTypography.inlineInfoIconSize,
            color: iconColor,
          ),
        ),
        const SizedBox(width: EventBottomModalTypography.inlineInfoIconGap),
        Expanded(child: Text(text, style: textStyle)),
      ],
    );
  }
}

class _StandardBottomModalTextContent extends ConsumerWidget {
  const _StandardBottomModalTextContent({
    required this.entry,
    this.titleStyle,
    this.titleSuffix,
  });

  final CalendarEntry entry;
  final TextStyle? titleStyle;
  final Widget? titleSuffix;

  static const double _kContentTop = AppSpacing.m;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mutedColor = scheme.onSurface.withValues(
      alpha: AppOpacity.secondaryContent,
    );
    final sectionLabelStyle = theme.textTheme.labelLarge?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final mutedBodyStyle = theme.textTheme.bodyMedium?.copyWith(
      color: mutedColor,
    );

    final descriptionText = entry.displayDescription;
    final noteText = entry.displayNote;
    final locationText = (entry.location ?? '').trim();
    final schedulesAsync = ref.watch(eventSchedulesForEntryProvider(entry.id));
    final isLesson = entry.type == CalendarEntryType.lesson;
    final assessmentLookupKey = isLesson
        ? schoolAssessmentLessonLookupKeyForEntry(entry)
        : null;
    final assessment = assessmentLookupKey == null
        ? null
        : ref.watch(schoolAssessmentForLessonKeyProvider(assessmentLookupKey));
    final lessonTitle = assessment?.kind.label ?? entry.eventName;
    final weekdaysAsync = isLesson
        ? ref.watch(
            lessonWeekdaysForEntryProvider(
              LessonWeekdaysLookup.fromEntry(entry),
            ),
          )
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.l,
        _kContentTop,
        AppSpacing.l,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (locationText.isNotEmpty) ...[
            CalendarEntryLocationRow(
              location: locationText,
              subtitleColor: scheme.onSurfaceVariant,
              mutedColor: scheme.onSurfaceVariant,
              textStyle: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              iconSize: 16,
            ),
            const SizedBox(height: AppSpacing.s),
          ],
          if (titleSuffix == null)
            Text(
              lessonTitle,
              semanticsLabel: CalendarPresentationTheme.cancelledTitleSemantics(
                lessonTitle,
                isCancelled: entry.isCancelled,
              ),
              style: _titleStyleFor(
                context,
                entry,
                titleStyle ?? theme.textTheme.titleLarge,
              ),
            )
          else
            Text.rich(
              TextSpan(
                text: lessonTitle,
                children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: titleSuffix,
                    ),
                  ),
                ],
              ),
              style: titleStyle ?? theme.textTheme.titleLarge,
            ),
          if (assessment != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              entry.eventName,
              style: theme.textTheme.titleMedium?.copyWith(
                color: CalendarPresentationTheme.assessmentTextColor(context),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.m),
          Text(
            calendarEntryTimeRangeText(entry, suffix: ' Uhr'),
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (isLesson && weekdaysAsync != null)
            weekdaysAsync.when(
              data: (weekdays) {
                final label = AppDateTime.formatLocalFullWeekdays(weekdays);
                if (label.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          if (isLesson) ...[
            const SizedBox(height: AppSpacing.m),
            HomeworkLessonPendingHint(
              entry: entry,
              accentColor: resolveCalendarEntryAccent(ref, entry),
            ),
          ],
          if (descriptionText.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.l),
            Text('Beschreibung', style: sectionLabelStyle),
            const SizedBox(height: AppSpacing.s),
            Text(descriptionText, style: mutedBodyStyle),
          ],
          if (noteText.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.l),
            Text('Notiz', style: sectionLabelStyle),
            const SizedBox(height: AppSpacing.s),
            Text(noteText, style: mutedBodyStyle),
          ],
          schedulesAsync.when(
            data: (schedules) {
              if (schedules.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.l),
                child: BottomModalScheduleSection(schedules: schedules),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.only(top: AppSpacing.l),
              child: SizedBox(
                height: 48,
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

TextStyle? _titleStyleFor(
  BuildContext context,
  CalendarEntry entry,
  TextStyle? style,
) => entry.isCancelled
    ? CalendarPresentationTheme.cancelledTitleStyle(context, style)
    : style;
