import '../../domain/models/calendar_entry.dart';
import '../../../../core/database/backend_enums.dart';
import 'calendar_series_edit_state.dart';

class CalendarEventFormState {
  CalendarEventFormState({
    required this.eventName,
    required this.type,
    this.description = '',
    this.location = '',
    this.note = '',
    required this.startTime,
    required this.endTime,
    this.choir = BackendChoir.unknown,
    this.additionalChoirs = const <BackendChoir>[],
    this.voices = const <BackendVoice>[],
    this.schoolTrack = BackendSchoolTrack.unknown,
    this.className,
    this.diet = BackendDiet.unknown,
    this.seriesEdit,
    this.subjectId,
    this.imagePaths = const <String>[],
    this.isTrip = false,
  });

  String eventName;
  CalendarEntryType type;
  String description;
  String location;
  String note;
  DateTime startTime;
  DateTime endTime;
  BackendChoir choir;

  /// Weitere Chöre des Termins neben [choir]. Die Auswahl bearbeitet nur
  /// [choir]; diese Chöre bleiben beim Speichern erhalten.
  final List<BackendChoir> additionalChoirs;
  List<BackendVoice> voices;
  BackendSchoolTrack schoolTrack;
  String? className;
  BackendDiet diet;

  /// Nur bei Serienterminen: RRULE und Serienzeitraum.
  final CalendarSeriesEditState? seriesEdit;

  /// Referenz auf [subjects] — nur für Serien-Stunden relevant.
  String? subjectId;

  /// Supabase-Storage-Pfade im Bucket [calendar_images].
  final List<String> imagePaths;

  /// Konzert- oder Reisetermin (`is_trip`), nur für Typ [CalendarEntryType.event].
  final bool isTrip;

  /// [choir] gefolgt von [additionalChoirs], ohne Unbekannte und Duplikate.
  List<BackendChoir> get allChoirs {
    final out = <BackendChoir>[];
    for (final c in [choir, ...additionalChoirs]) {
      if (c != BackendChoir.unknown && !out.contains(c)) out.add(c);
    }
    return out;
  }

  /// Hinweistext zu weiteren Chören, die die Auswahl nicht anzeigt.
  String? get additionalChoirsHint {
    final others = allChoirs.where((c) => c != choir).toList();
    if (others.isEmpty) return null;
    final labels = others.map((c) => c.displayLabel).join(', ');
    return 'Weitere Chöre: $labels (bleiben erhalten)';
  }

  bool get isRecurringEntry => seriesEdit != null;

  /// Mindestens eine Zielgruppe für den Termin (Chor, Stimmen, Schulzweig oder Klasse).
  bool get hasAudienceSelection => audienceIsSet(
        choir: choir,
        voices: voices,
        schoolTrack: schoolTrack,
        className: className,
      );

  static bool audienceIsSet({
    required BackendChoir choir,
    required List<BackendVoice> voices,
    required BackendSchoolTrack schoolTrack,
    required String? className,
  }) {
    if (choir != BackendChoir.unknown) return true;
    if (voices.any((v) => v != BackendVoice.unknown)) return true;
    if (schoolTrack != BackendSchoolTrack.unknown) return true;
    final cls = className?.trim();
    return cls != null && cls.isNotEmpty;
  }

  CalendarEventFormState copyWith({
    String? eventName,
    CalendarEntryType? type,
    String? description,
    String? location,
    String? note,
    DateTime? startTime,
    DateTime? endTime,
    BackendChoir? choir,
    List<BackendChoir>? additionalChoirs,
    List<BackendVoice>? voices,
    BackendSchoolTrack? schoolTrack,
    String? className,
    BackendDiet? diet,
    CalendarSeriesEditState? seriesEdit,
    String? subjectId,
    List<String>? imagePaths,
    bool? isTrip,
    bool clearClassName = false,
    bool clearSeriesEdit = false,
    bool clearSubjectId = false,
  }) {
    return CalendarEventFormState(
      eventName: eventName ?? this.eventName,
      type: type ?? this.type,
      description: description ?? this.description,
      location: location ?? this.location,
      note: note ?? this.note,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      choir: choir ?? this.choir,
      additionalChoirs: additionalChoirs ?? this.additionalChoirs,
      voices: voices ?? this.voices,
      schoolTrack: schoolTrack ?? this.schoolTrack,
      className: clearClassName ? null : (className ?? this.className),
      diet: diet ?? this.diet,
      seriesEdit: clearSeriesEdit ? null : (seriesEdit ?? this.seriesEdit),
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      imagePaths: imagePaths ?? this.imagePaths,
      isTrip: isTrip ?? this.isTrip,
    );
  }
}
