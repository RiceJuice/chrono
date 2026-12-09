import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:flutter/material.dart';

import '../../../domain/calendar_entry_span.dart';
import '../../../domain/models/calendar_entry.dart';
import 'calendar_marker_color_resolver.dart';

export 'calendar_marker_color_palette.dart';
export 'calendar_marker_color_resolver.dart';

/// Höchstzahl der Punkte unter einer Tageszahl.
const int kCalendarDayMarkerMaxDots = 3;

/// Ob ein Eintrag mehrtägig ist (z. B. Reise) und deshalb als verketteter
/// Punkt über mehrere Tage erscheint: weder Unterricht, Mahlzeit, Ferien noch
/// Chorserie.
bool isCalendarMultiDayBarEntry(CalendarEntry entry) {
  if (!_contributesToDayMarkers(entry)) return false;
  return calendarEntrySpan(entry).isMultiDay;
}

DateTime normalizeCalendarDay(DateTime day) => AppDateTime.localDay(day);

/// Unterricht, Mahlzeiten, Ferien und regelmäßige Chorproben aus
/// `calendar_series` erscheinen nur in der Tagesliste, nicht unter der
/// Tageszahl.
bool _contributesToDayMarkers(CalendarEntry entry) {
  switch (entry.type) {
    case CalendarEntryType.lesson:
    case CalendarEntryType.meal:
    case CalendarEntryType.breakType:
      return false;
    case CalendarEntryType.choir:
      return !entry.isRecurringInstance;
    case CalendarEntryType.event:
      return true;
  }
}

/// Farbidentität einer Markierung: Typ und Chor. Die Farbe selbst liefert der
/// [CalendarMarkerColorResolver], weil sie vom Filter abhängt.
@immutable
class CalendarMarkerTone {
  const CalendarMarkerTone({required this.type, required this.choir});

  factory CalendarMarkerTone.of(CalendarEntry entry) =>
      CalendarMarkerTone(type: entry.type, choir: entry.choir);

  final CalendarEntryType type;
  final BackendChoir choir;

  @override
  bool operator ==(Object other) =>
      other is CalendarMarkerTone && other.type == type && other.choir == choir;

  @override
  int get hashCode => Object.hash(type, choir);

  @override
  String toString() => 'CalendarMarkerTone(${type.name}, ${choir.name})';
}

/// Mehrtägiger Termin an einem seiner Tage: ein Punkt, verbunden mit dem
/// Vortag ([connectsBefore]) und dem Folgetag ([connectsAfter]).
@immutable
class CalendarMultiDayMarker {
  const CalendarMultiDayMarker({
    required this.entryId,
    required this.title,
    required this.tone,
    required this.dayNumber,
    required this.dayCount,
    required this.connectsBefore,
    required this.connectsAfter,
  });

  final String entryId;
  final String title;
  final CalendarMarkerTone tone;

  /// Tag des Termins, ab 1.
  final int dayNumber;
  final int dayCount;
  final bool connectsBefore;
  final bool connectsAfter;

  /// Text für VoiceOver und TalkBack, z. B. „Konzertreise, Tag 2 von 4“.
  String get semanticsLabel {
    final name = title.trim().isEmpty ? 'Mehrtägiger Termin' : title.trim();
    return '$name, Tag $dayNumber von $dayCount';
  }
}

/// Markierung eines Tages im Monatsraster und im Wochenkopf.
@immutable
class CalendarDayMarkerData {
  const CalendarDayMarkerData({
    required this.tones,
    required this.eventCount,
    this.multiDay,
  });

  /// Verschiedene Farbidentitäten des Tages, sortiert nach erstem Beginn.
  /// Leer, wenn [multiDay] gesetzt ist: dann zeigt der Tag nur den Punkt des
  /// mehrtägigen Termins.
  final List<CalendarMarkerTone> tones;

  /// Anzahl der Termine, die zur Markierung beitragen.
  final int eventCount;

  final CalendarMultiDayMarker? multiDay;

  bool get isEmpty => multiDay == null && tones.isEmpty;
}

/// Farben der Punkte eines Tages: ein Punkt je Farbe, in der Reihenfolge des
/// ersten Beginns, höchstens [kCalendarDayMarkerMaxDots].
List<Color> calendarDayMarkerDotColors(
  CalendarDayMarkerData? marker,
  CalendarMarkerColorResolver resolver,
) {
  if (marker == null) return const <Color>[];
  final multiDay = marker.multiDay;
  if (multiDay != null) return <Color>[resolver.colorFor(multiDay.tone)];
  final colors = <Color>[];
  for (final tone in marker.tones) {
    final color = resolver.colorFor(tone);
    if (colors.contains(color)) continue;
    colors.add(color);
    if (colors.length == kCalendarDayMarkerMaxDots) break;
  }
  return colors;
}

class _MultiDayCandidate {
  _MultiDayCandidate(this.entry, this.span);

  final CalendarEntry entry;
  final CalendarEntrySpan span;
}

/// Baut die Markierungen je lokalem Tag (Mitternacht).
///
/// * Eintägige Termine: je Farbidentität ein Eintrag, sortiert nach dem
///   frühesten Beginn an diesem Tag.
/// * Mehrtägige Termine ([isCalendarMultiDayBarEntry]): an jedem ihrer Tage
///   genau ein Punkt. Überlappen sich zwei, zählt der früher beginnende.
///   Verbunden wird nur mit Nachbartagen, an denen derselbe Termin gilt.
Map<DateTime, CalendarDayMarkerData> buildCalendarDayMarkers(
  List<CalendarEntry> entries,
) {
  final firstStartByToneByDay = <DateTime, Map<CalendarMarkerTone, DateTime>>{};
  final idsByDay = <DateTime, Set<String>>{};
  final multiDayByDay = <DateTime, _MultiDayCandidate>{};

  for (final entry in entries) {
    if (!_contributesToDayMarkers(entry)) continue;
    final span = calendarEntrySpan(entry);

    if (span.isMultiDay) {
      final candidate = _MultiDayCandidate(entry, span);
      for (final day in span.days) {
        idsByDay.putIfAbsent(day, () => <String>{}).add(entry.id);
        final current = multiDayByDay[day];
        if (current == null || _isEarlier(candidate, current)) {
          multiDayByDay[day] = candidate;
        }
      }
      continue;
    }

    final day = span.days.first;
    idsByDay.putIfAbsent(day, () => <String>{}).add(entry.id);
    final tones = firstStartByToneByDay.putIfAbsent(
      day,
      () => <CalendarMarkerTone, DateTime>{},
    );
    final tone = CalendarMarkerTone.of(entry);
    final known = tones[tone];
    if (known == null || span.start.isBefore(known)) {
      tones[tone] = span.start;
    }
  }

  final result = <DateTime, CalendarDayMarkerData>{};
  final days = <DateTime>{...idsByDay.keys};
  for (final day in days) {
    final eventCount = idsByDay[day]?.length ?? 0;
    final winner = multiDayByDay[day];
    if (winner != null) {
      final previous = multiDayByDay[AppDateTime.addLocalCalendarDays(day, -1)];
      final next = multiDayByDay[AppDateTime.addLocalCalendarDays(day, 1)];
      result[day] = CalendarDayMarkerData(
        tones: const <CalendarMarkerTone>[],
        eventCount: eventCount,
        multiDay: CalendarMultiDayMarker(
          entryId: winner.entry.id,
          title: winner.entry.eventName,
          tone: CalendarMarkerTone.of(winner.entry),
          dayNumber: winner.span.days.indexOf(day) + 1,
          dayCount: winner.span.days.length,
          connectsBefore: identical(previous, winner),
          connectsAfter: identical(next, winner),
        ),
      );
      continue;
    }

    final tones = firstStartByToneByDay[day];
    if (tones == null || tones.isEmpty) continue;
    final ordered = tones.entries.toList()
      ..sort((a, b) {
        final byStart = a.value.compareTo(b.value);
        if (byStart != 0) return byStart;
        final byType = a.key.type.index.compareTo(b.key.type.index);
        if (byType != 0) return byType;
        return a.key.choir.index.compareTo(b.key.choir.index);
      });
    result[day] = CalendarDayMarkerData(
      tones: List<CalendarMarkerTone>.unmodifiable(ordered.map((e) => e.key)),
      eventCount: eventCount,
    );
  }
  return result;
}

bool _isEarlier(_MultiDayCandidate a, _MultiDayCandidate b) {
  final byStart = a.span.start.compareTo(b.span.start);
  if (byStart != 0) return byStart < 0;
  return a.entry.id.compareTo(b.entry.id) < 0;
}
