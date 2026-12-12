import 'package:flutter/material.dart';
import 'calendar_entry_display_text.dart';
import '../../../../core/database/backend_enums.dart';

enum CalendarEntryType { lesson, meal, event, choir, breakType }

class CalendarEntry {
  final String id;
  final String eventName;
  final String? description;
  final String? note;
  final String? location;
  final DateTime startTime;
  final DateTime endTime;
  final List<String>? imageUrls;
  final Color accentColor;
  final CalendarEntryType type;
  final BackendChoir choir;

  /// Alle Chöre des Termins; [choir] ist der erste (Anzeige und Farbe).
  final List<BackendChoir> choirs;
  final BackendVoice voice;
  final List<BackendVoice> voices;
  final BackendSchoolTrack schoolTrack;
  final BackendDiet diet;

  /// Genaue Kennzeichnung für Gerichte (Foto-Badge im Speiseplan).
  final MealDietKind dietKind;
  final String? className;
  final List<String>? imagePaths;
  final List<String>? tags;
  final String? userId;
  final String? seriesId;
  final DateTime? recurrenceId;
  final bool isRecurringInstance;
  final String? subjectId;

  /// Konzert- oder Reisetermin (`is_trip`).
  final bool isTrip;

  /// Ausdrücklich ausgefallener Termin (`is_cancelled`), z. B. Serien-Ausnahme.
  final bool isCancelled;

  /// Beginn des ersten Ablaufplan-Punkts (UTC), falls vorhanden.
  final DateTime? firstScheduleStart;

  /// Ende des letzten Ablaufplan-Punkts (UTC); ohne Ende zählt der Beginn.
  final DateTime? lastScheduleEnd;

  CalendarEntry({
    required this.id,
    required this.eventName,
    this.description,
    this.note,
    this.location,
    required this.startTime,
    required this.endTime,
    this.imageUrls,
    required this.accentColor,
    required this.type,
    BackendChoir choir = BackendChoir.unknown,
    List<BackendChoir>? choirs,
    this.voice = BackendVoice.unknown,
    this.voices = const <BackendVoice>[],
    this.schoolTrack = BackendSchoolTrack.unknown,
    this.diet = BackendDiet.unknown,
    this.dietKind = MealDietKind.unknown,
    this.className,
    this.imagePaths,
    this.tags,
    this.userId,
    this.seriesId,
    this.recurrenceId,
    this.isRecurringInstance = false,
    this.subjectId,
    this.isTrip = false,
    this.isCancelled = false,
    this.firstScheduleStart,
    this.lastScheduleEnd,
  }) : choirs =
           choirs ??
           (choir == BackendChoir.unknown
               ? const <BackendChoir>[]
               : <BackendChoir>[choir]),
       choir = (choirs != null && choirs.isNotEmpty) ? choirs.first : choir;

  String get displayDescription => calendarEntryDisplayText(description);
  String get displayNote => calendarEntryDisplayText(note);

  /// Individueller Musikunterricht hat eine eigene Farbe pro Unterrichtsart.
  String? get accentPreferenceKey {
    if (seriesId == 'music-lesson:voice' ||
        seriesId == 'music-lesson:instrument') {
      return seriesId;
    }
    return subjectId;
  }

  CalendarEntry copyWith({
    List<String>? imageUrls,
    String? note,
    String? seriesId,
    DateTime? recurrenceId,
    bool? isRecurringInstance,
    Color? accentColor,
    String? subjectId,
    bool clearSubjectId = false,
    List<BackendChoir>? choirs,
    bool? isTrip,
    bool? isCancelled,
    DateTime? firstScheduleStart,
    DateTime? lastScheduleEnd,
    bool clearFirstScheduleStart = false,
    bool clearLastScheduleEnd = false,
  }) {
    return CalendarEntry(
      id: id,
      eventName: eventName,
      description: description,
      note: note ?? this.note,
      location: location,
      startTime: startTime,
      endTime: endTime,
      imageUrls: imageUrls ?? this.imageUrls,
      accentColor: accentColor ?? this.accentColor,
      type: type,
      choir: choirs == null
          ? choir
          : (choirs.isEmpty ? BackendChoir.unknown : choirs.first),
      choirs: choirs ?? this.choirs,
      voice: voice,
      voices: voices,
      schoolTrack: schoolTrack,
      diet: diet,
      dietKind: dietKind,
      className: className,
      imagePaths: imagePaths,
      tags: tags,
      userId: userId,
      seriesId: seriesId ?? this.seriesId,
      recurrenceId: recurrenceId ?? this.recurrenceId,
      isRecurringInstance: isRecurringInstance ?? this.isRecurringInstance,
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      isTrip: isTrip ?? this.isTrip,
      isCancelled: isCancelled ?? this.isCancelled,
      firstScheduleStart: clearFirstScheduleStart
          ? null
          : (firstScheduleStart ?? this.firstScheduleStart),
      lastScheduleEnd: clearLastScheduleEnd
          ? null
          : (lastScheduleEnd ?? this.lastScheduleEnd),
    );
  }
}
