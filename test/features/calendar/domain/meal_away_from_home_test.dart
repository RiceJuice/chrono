import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/meal_away_from_home.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _meal({
  List<BackendChoir> choirs = const [],
  String? location,
  CalendarEntryType type = CalendarEntryType.meal,
}) => CalendarEntry(
  id: 'm',
  eventName: 'Abendessen',
  startTime: DateTime.utc(2025, 12, 19, 17),
  endTime: DateTime.utc(2025, 12, 19, 17, 45),
  accentColor: Colors.orange,
  type: type,
  choirs: choirs,
  location: location,
);

void main() {
  test('Chor-Mahlzeit mit Ort ist außer Haus', () {
    final entry = _meal(
      choirs: [BackendChoir.giehl],
      location: ' Schulaula St. Wolfgang ',
    );
    expect(mealAwayFromHomeLocation(entry), 'Schulaula St. Wolfgang');
    expect(mealAwayFromHomeLabel(entry), 'Außer Haus: Schulaula St. Wolfgang');
  });

  test('Hausessen mit Ort ist nicht außer Haus', () {
    expect(mealAwayFromHomeLabel(_meal(location: 'Speisesaal')), isNull);
  });

  test('vorgezogene Chor-Mahlzeit ohne Ort ist nicht außer Haus', () {
    expect(mealAwayFromHomeLabel(_meal(choirs: [BackendChoir.giehl])), isNull);
    expect(
      mealAwayFromHomeLabel(_meal(choirs: [BackendChoir.giehl], location: ' ')),
      isNull,
    );
  });

  test('nur Mahlzeiten', () {
    expect(
      mealAwayFromHomeLabel(
        _meal(
          choirs: [BackendChoir.giehl],
          location: 'Goldachhalle',
          type: CalendarEntryType.event,
        ),
      ),
      isNull,
    );
  });
}
