import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as fr;
import 'package:table_calendar/table_calendar.dart' show CalendarFormat;

import '../../../../core/haptics/app_haptics.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/time/app_date_time.dart';
import '../../../login/presentation/providers/profile_gate_provider.dart';
import '../../domain/models/calendar_entry.dart';
import '../../domain/repositories/calendar_repository.dart';

export 'filter/calendar/calendar_filter_options_providers.dart';
export 'filter/calendar/calendar_filtered_entries_providers.dart';
export 'filter/calendar/calendar_filters_provider.dart';
export 'filter/calendar/calendar_filters_state.dart';
export 'filter/search/search_filters_provider.dart';
part 'calendar_providers.g.dart';

/// Ob das View-Mode-Overlay des Kalenders offen ist.
///
/// Liegt bewusst außerhalb des [CalendarPage]-States, weil das persistente
/// Shell-Scaffold den Abdunkelungs-Scrim über der [MainNavigationBar] anhand
/// dieses Werts zeichnet (die Navbar lebt im Shell, nicht mehr in der Page).
class CalendarViewModeOverlayOpen extends fr.Notifier<bool> {
  @override
  bool build() => false;

  void set({required bool isOpen}) => state = isOpen;
}

final calendarViewModeOverlayOpenProvider =
    fr.NotifierProvider<CalendarViewModeOverlayOpen, bool>(
      CalendarViewModeOverlayOpen.new,
    );

typedef CalendarEntryLocalRange = ({
  DateTime startInclusive,
  DateTime endExclusive,
});

/// Ursache der letzten [SelectedDay]-Änderung — steuert z. B. den Appear-Bounce
/// in [CalendarDaySelectionAppear] (nur bei [external], nicht bei [tap]).
enum CalendarDaySelectionOrigin { tap, external }

class CalendarDaySelectionOriginTracker
    extends fr.Notifier<CalendarDaySelectionOrigin> {
  /// Wird nur in [SelectedDay.update] erhöht — verhindert Appear beim Kaltstart.
  int changeGeneration = 0;

  @override
  CalendarDaySelectionOrigin build() => CalendarDaySelectionOrigin.external;

  void setOrigin(CalendarDaySelectionOrigin origin) {
    state = origin;
    changeGeneration++;
  }
}

final calendarDaySelectionOriginProvider =
    fr.NotifierProvider<
      CalendarDaySelectionOriginTracker,
      CalendarDaySelectionOrigin
    >(CalendarDaySelectionOriginTracker.new);

@riverpod
class SelectedDay extends _$SelectedDay {
  @override
  DateTime build() {
    return AppDateTime.todayLocal();
  }

  void update(
    DateTime newDate, {
    bool haptic = true,
    CalendarDaySelectionOrigin origin = CalendarDaySelectionOrigin.external,
  }) {
    final next = AppDateTime.localDay(newDate);
    if (state.year == next.year &&
        state.month == next.month &&
        state.day == next.day) {
      return;
    }
    ref.read(calendarDaySelectionOriginProvider.notifier).setOrigin(origin);
    if (haptic) {
      AppHaptics.selection();
    }
    state = next;
  }
}

@riverpod
class FocusedDay extends _$FocusedDay {
  @override
  DateTime build() {
    return AppDateTime.todayLocal();
  }

  void update(DateTime newDay) {
    state = AppDateTime.localDay(newDay);
  }
}

/// Leichter Vorschau-Tag während horizontalem Wischen im mobilen Wochenraster.
/// Nur der Header lauscht darauf — [selectedDayProvider]/[focusedDayProvider]
/// werden erst nach dem Snap gesetzt, damit nicht die ganze Woche neu lädt.
class WeekScheduleScrollDay extends fr.Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void setPreview(DateTime day) {
    state = AppDateTime.localDay(day);
  }

  void clear() {
    state = null;
  }
}

final weekScheduleScrollDayProvider =
    fr.NotifierProvider<WeekScheduleScrollDay, DateTime?>(
      WeekScheduleScrollDay.new,
    );

@riverpod
CalendarRepository calendarRepository(Ref ref) {
  final musicLessons = ref.watch(
    profileGateDataProvider.select((profile) => profile.musicLessons),
  );
  return CalendarRepository(ref.watch(dbProvider), musicLessons: musicLessons);
}

@riverpod
class CalendarEntries extends _$CalendarEntries {
  @override
  Stream<List<CalendarEntry>> build() {
    final repository = ref.watch(calendarRepositoryProvider);
    final day = ref.watch(selectedDayProvider);
    return repository.watchEntriesForDay(day);
  }
}

@riverpod
class CalendarEntriesForDay extends _$CalendarEntriesForDay {
  @override
  Stream<List<CalendarEntry>> build(DateTime day) {
    final repository = ref.watch(calendarRepositoryProvider);
    return repository.watchEntriesForDay(day);
  }
}

final calendarEntriesByQueryProvider =
    fr.StreamProvider.family<List<CalendarEntry>, String>((ref, query) {
      final repository = ref.watch(calendarRepositoryProvider);
      return repository.watchEntriesByQuery(query);
    });

final calendarEntriesInLocalRangeProvider =
    fr.StreamProvider.family<List<CalendarEntry>, CalendarEntryLocalRange>((
      ref,
      range,
    ) {
      final repository = ref.watch(calendarRepositoryProvider);
      return repository.watchEntriesInLocalRange(
        startInclusive: range.startInclusive,
        endExclusive: range.endExclusive,
      );
    });

final calendarBreakDaysInLocalRangeProvider =
    fr.StreamProvider.family<Set<DateTime>, CalendarEntryLocalRange>((
      ref,
      range,
    ) {
      final repository = ref.watch(calendarRepositoryProvider);
      return repository.watchBreakDaysInLocalRange(
        startInclusive: range.startInclusive,
        endExclusive: range.endExclusive,
      );
    });

final calendarHolidayDaysInLocalRangeProvider =
    fr.StreamProvider.family<Set<DateTime>, CalendarEntryLocalRange>((
      ref,
      range,
    ) {
      final repository = ref.watch(calendarRepositoryProvider);
      return repository.watchHolidayDaysInLocalRange(
        startInclusive: range.startInclusive,
        endExclusive: range.endExclusive,
      );
    });

final calendarAllEntriesProvider = fr.StreamProvider<List<CalendarEntry>>((
  ref,
) {
  final repository = ref.watch(calendarRepositoryProvider);
  return repository.watchAllEntries();
});

class CalendarSearchInputFocus extends fr.Notifier<bool> {
  @override
  bool build() => false;

  void update(bool isFocused) {
    if (state == isFocused) return;
    state = isFocused;
  }

  void dismiss() => update(false);
}

final calendarSearchInputFocusedProvider =
    fr.NotifierProvider<CalendarSearchInputFocus, bool>(
      CalendarSearchInputFocus.new,
    );

/// Kurzzeit-Guard: natives `deactivateSearch` nach Tab-Lupen-Tap ignorieren,
/// damit `onSearchActiveChanged(false)` den Flutter-Suchmodus nicht sofort schließt.
class CalendarSearchNativeCollapseGuard extends fr.Notifier<bool> {
  @override
  bool build() => false;

  void arm() => state = true;

  void disarm() => state = false;
}

final calendarSearchNativeCollapseGuardProvider =
    fr.NotifierProvider<CalendarSearchNativeCollapseGuard, bool>(
      CalendarSearchNativeCollapseGuard.new,
    );

/// Globale Startposition der Tab-Lupe für die Morph-Animation in die Suchleiste.
class CalendarSearchMorphOrigin extends fr.Notifier<Rect?> {
  @override
  Rect? build() => null;

  void set(Rect origin) => state = origin;

  void clear() => state = null;
}

final calendarSearchMorphOriginProvider =
    fr.NotifierProvider<CalendarSearchMorphOrigin, Rect?>(
      CalendarSearchMorphOrigin.new,
    );

/// Ob der globale Kalender-Suchmodus aktiv ist (Shell-Overlay + Bottom-Bar).
class CalendarSearchOpen extends fr.Notifier<bool> {
  @override
  bool build() => false;

  void open() => state = true;

  void close() => state = false;
}

final calendarSearchOpenProvider =
    fr.NotifierProvider<CalendarSearchOpen, bool>(CalendarSearchOpen.new);

/// Live-Suchtext aus der unteren Suchleiste (Debounce im [CalendarSearchLayer]).
class CalendarSearchQuery extends fr.Notifier<String> {
  @override
  String build() => '';

  void updateQuery(String query) => state = query;

  void clear() => state = '';
}

final calendarSearchQueryProvider =
    fr.NotifierProvider<CalendarSearchQuery, String>(CalendarSearchQuery.new);

/// Aktuelles Format (Woche, zwei Wochen, Monat) des Kalender-Headers.
///
/// Liegt im Provider statt im Widget-State, damit der Zustand erhalten bleibt,
/// wenn der Header beim Wechsel in die Suche und zurück neu aufgebaut wird.
class CalendarHeaderFormat extends fr.Notifier<CalendarFormat> {
  @override
  CalendarFormat build() => CalendarFormat.month;

  void set(CalendarFormat format) => state = format;
}

final calendarHeaderFormatProvider =
    fr.NotifierProvider<CalendarHeaderFormat, CalendarFormat>(
      CalendarHeaderFormat.new,
    );
