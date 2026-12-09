// Testdaten des Studien-Testkontos (Schülerkonto, Chor Giehl) für die
// Think-Aloud-Aufgaben A1, A2, A4 und A5 (E02).
//
// Stand 09.12.2026, nur gelesen aus `calendar_events`, `event_schedules`
// und `calendar_series` (Produktion). Zeiten sind Ortszeit Europe/Berlin.
// Regelmäßige Chorproben aus `calendar_series` fehlen absichtlich: Sie
// erzeugen keine Markierung. Mahlzeiten sind enthalten, damit die Tests
// zeigen, dass sie keine Punkte erzeugen.

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';

DateTime _t(String local) => DateTime.parse(local).toUtc();

CalendarEntry _row(
  String id,
  CalendarEntryType type,
  String name,
  String start,
  String end, {
  List<BackendChoir> choirs = const [BackendChoir.giehl],
  bool seriesOverride = false,
  bool isTrip = false,
  String? firstSchedule,
  String? lastSchedule,
}) {
  return CalendarEntry(
    id: id,
    eventName: name,
    startTime: _t(start),
    endTime: _t(end),
    accentColor: Colors.blue,
    type: type,
    choir: choirs.isEmpty ? BackendChoir.unknown : choirs.first,
    choirs: choirs,
    seriesId: seriesOverride ? 'series-$id' : null,
    isTrip: isTrip,
    firstScheduleStart: firstSchedule == null ? null : _t(firstSchedule),
    lastScheduleEnd: lastSchedule == null ? null : _t(lastSchedule),
  );
}

CalendarEntry _meal(String id, String name, String start, String end) =>
    _row(id, CalendarEntryType.meal, name, start, end, choirs: const []);

const _ev = CalendarEntryType.event;
const _ch = CalendarEntryType.choir;
const _dkmAll = [
  BackendChoir.dkm,
  BackendChoir.giehl,
  BackendChoir.raedlinger,
  BackendChoir.schola,
];

/// Termine und Mahlzeiten Mai bis Juli 2026.
final List<CalendarEntry> studyAccountEntries = [
  // Mai 2026 (A5)
  _row(
    'e7a45193',
    _ch,
    'Spatzensamstag',
    '2026-05-09 09:00',
    '2026-05-09 13:00',
  ),
  _row(
    '8c8f8cee',
    _ch,
    'Chorprobe',
    '2026-05-11 14:30',
    '2026-05-11 15:30',
    choirs: const [BackendChoir.szuczies, BackendChoir.giehl, BackendChoir.dkm],
  ),
  _row(
    '74dd781b',
    _ch,
    'Chorprobe',
    '2026-05-11 16:00',
    '2026-05-11 17:00',
    choirs: const [BackendChoir.szuczies, BackendChoir.giehl, BackendChoir.dkm],
  ),
  _row(
    'bc61c0bf',
    _ch,
    'Chorprobe',
    '2026-05-11 17:15',
    '2026-05-11 18:30',
    choirs: const [BackendChoir.dkm, BackendChoir.giehl],
  ),
  _row(
    'a3e8e647',
    _ch,
    'Chorprobe',
    '2026-05-12 14:30',
    '2026-05-12 15:30',
    choirs: const [
      BackendChoir.dkm,
      BackendChoir.giehl,
      BackendChoir.raedlinger,
    ],
  ),
  _row(
    '5253f434',
    _ch,
    'Chorprobe',
    '2026-05-12 16:00',
    '2026-05-12 17:00',
    choirs: const [
      BackendChoir.dkm,
      BackendChoir.giehl,
      BackendChoir.raedlinger,
    ],
  ),
  _row('abfe7562', _ch, 'Gesamtprobe', '2026-05-13 16:00', '2026-05-13 17:15'),
  _row('8bc795b6', _ev, 'Domamt', '2026-05-13 19:00', '2026-05-13 20:30'),
  _row('59b7aa87', _ev, 'Prozession', '2026-05-13 20:00', '2026-05-13 21:15'),
  _row('50413bf6', _ev, 'Domamt', '2026-05-14 10:00', '2026-05-14 11:30'),
  _row(
    'aa5ad0e4',
    _ch,
    'Gesamtprobe',
    '2026-05-15 13:30',
    '2026-05-15 15:00',
    choirs: const [
      BackendChoir.giehl,
      BackendChoir.dkm,
      BackendChoir.raedlinger,
      BackendChoir.szuczies,
    ],
  ),
  _row(
    '391185aa',
    _ch,
    'Pfingstgruppe',
    '2026-05-15 15:00',
    '2026-05-15 16:00',
  ),
  _row(
    'fd675b31',
    _ev,
    'Konzert & Köln',
    '2026-05-16 19:30',
    '2026-05-16 20:30',
    choirs: const [],
  ),
  _row(
    '44b86274',
    _ch,
    'Chorprobe',
    '2026-05-18 14:30',
    '2026-05-18 15:30',
    choirs: const [
      BackendChoir.dkm,
      BackendChoir.giehl,
      BackendChoir.raedlinger,
    ],
  ),
  _row(
    '0e75de4e',
    _ch,
    'Chorprobe',
    '2026-05-18 16:00',
    '2026-05-18 17:00',
    choirs: const [
      BackendChoir.dkm,
      BackendChoir.giehl,
      BackendChoir.raedlinger,
    ],
  ),
  _row(
    'ea15245d',
    _ch,
    'Chorprobe',
    '2026-05-18 17:15',
    '2026-05-18 18:30',
    choirs: const [
      BackendChoir.dkm,
      BackendChoir.giehl,
      BackendChoir.raedlinger,
    ],
  ),
  _row(
    '7eaa769b',
    _ch,
    'Chorprobe',
    '2026-05-19 14:30',
    '2026-05-19 15:30',
    choirs: const [BackendChoir.giehl, BackendChoir.raedlinger],
  ),
  _row(
    'cc701e45',
    _ch,
    'Chorprobe',
    '2026-05-19 16:00',
    '2026-05-19 17:00',
    choirs: const [BackendChoir.giehl, BackendChoir.raedlinger],
  ),
  _row(
    '2738fd45',
    _ch,
    'Chorprobe',
    '2026-05-20 14:30',
    '2026-05-20 15:30',
    choirs: const [BackendChoir.giehl, BackendChoir.raedlinger],
  ),
  _row(
    '43e6fa85',
    _ch,
    'Chorprobe',
    '2026-05-20 16:00',
    '2026-05-20 17:00',
    choirs: const [BackendChoir.giehl, BackendChoir.raedlinger],
  ),
  _row('e5f118d8', _ch, 'GP Jazz', '2026-05-21 10:30', '2026-05-21 12:05'),
  _row('4323add0', _ch, 'GP BWQ', '2026-05-21 12:30', '2026-05-21 13:30'),
  _row(
    '6ff18d47',
    _ch,
    'Chorprobe SATB',
    '2026-05-22 13:30',
    '2026-05-22 14:30',
  ),
  _row(
    '9ea47327',
    _ch,
    'Probe Pfingstgruppe',
    '2026-05-22 14:30',
    '2026-05-22 15:15',
  ),
  _row(
    'da656a8d',
    _ch,
    'Einsingen PfingstGr',
    '2026-05-23 14:00',
    '2026-05-23 15:00',
  ),
  _row(
    '24724dab',
    _ch,
    'Vesper Pfingstgruppe',
    '2026-05-23 15:00',
    '2026-05-23 16:00',
  ),
  _row(
    'bae521c7',
    _ev,
    'Frühstück',
    '2026-05-24 08:59',
    '2026-05-24 10:59',
    choirs: const [],
  ),
  _row(
    'fb6f9b67',
    _ch,
    'Einsingen Pfingstgruppe',
    '2026-05-24 09:00',
    '2026-05-24 10:00',
  ),
  _row('61845495', _ev, 'Messe', '2026-05-24 10:00', '2026-05-24 11:45'),
  _meal(
    'm0504a',
    'Rigatoni mit Kräuterrahm',
    '2026-05-04 12:50',
    '2026-05-04 13:15',
  ),
  _meal(
    'm0504b',
    'Wiener und Debreziner',
    '2026-05-04 18:30',
    '2026-05-04 19:00',
  ),
  _meal(
    'm0505a',
    'Chicken Wings mit Twister',
    '2026-05-05 12:50',
    '2026-05-05 13:15',
  ),
  _meal('m0506a', 'Gebratene Nudeln', '2026-05-06 12:50', '2026-05-06 13:15'),
  _meal(
    'm0507a',
    'Hausgemachter Kartoffelstrudel',
    '2026-05-07 12:50',
    '2026-05-07 13:15',
  ),
  _meal(
    'm0508a',
    'Apfelstrudel mit Vanillesoße',
    '2026-05-08 12:50',
    '2026-05-08 13:15',
  ),
  _meal('m0510a', 'Spätzle-Pfanne', '2026-05-10 12:50', '2026-05-10 13:15'),
  _meal(
    'm0518a',
    'Hähnchen-Döner mit Tsatziki',
    '2026-05-18 12:50',
    '2026-05-18 13:15',
  ),
  _meal(
    'm0518b',
    'Zitronen-Kräuterpasta',
    '2026-05-18 18:00',
    '2026-05-18 19:00',
  ),
  _meal(
    'm0519a',
    'Vegetarischer Kartoffelflammkuchen',
    '2026-05-19 12:50',
    '2026-05-19 13:15',
  ),
  _meal(
    'm0519b',
    'Holzfällerbrot mit Raclette-Käse',
    '2026-05-19 18:00',
    '2026-05-19 19:00',
  ),
  _meal(
    'm0523a',
    'Gebackener Blumenkohl mit Pommes',
    '2026-05-23 12:50',
    '2026-05-23 13:15',
  ),

  // Juni 2026 (A1, A2)
  _row(
    '73b035ef',
    _ev,
    'Vesper im Dom',
    '2026-06-03 15:00',
    '2026-06-03 16:00',
    choirs: _dkmAll,
  ),
  _row(
    '0c5dc565',
    _ev,
    'Messe im Dom',
    '2026-06-04 08:30',
    '2026-06-04 09:30',
    choirs: _dkmAll,
  ),
  _row(
    'aeada139',
    _ev,
    'Vesper im Dom',
    '2026-06-04 15:00',
    '2026-06-04 16:00',
    choirs: _dkmAll,
  ),
  _row(
    'd9b370d5',
    _ev,
    'Konzert Mallersdorf',
    '2026-06-13 19:00',
    '2026-06-13 20:00',
    firstSchedule: '2026-06-13 13:45',
  ),
  _row(
    'f7fc76fc',
    _ev,
    'Konzert Viechtach – „DOMSPATZEN, JAZZ & SOUL“',
    '2026-06-14 19:00',
    '2026-06-14 20:00',
    firstSchedule: '2026-06-14 09:00',
  ),
  _row(
    '8e5747ab',
    _ev,
    'Konzert Schnaittenbach',
    '2026-06-20 13:30',
    '2026-06-20 22:15',
    firstSchedule: '2026-06-20 13:30',
  ),
  _row(
    '8c015f7d',
    _ev,
    'Konzert Hilpoltstein',
    '2026-06-21 11:45',
    '2026-06-21 21:15',
    firstSchedule: '2026-06-21 11:45',
  ),
  // A1: entfallene Chorproben sind Overrides einer Chorserie mit Namen
  // „entfällt“ (keine Absage-Zeile) und waren schon bisher markiert.
  _row(
    'a962c57c',
    _ch,
    'entfällt',
    '2026-06-22 14:30',
    '2026-06-22 15:30',
    seriesOverride: true,
  ),
  _row(
    'd9d87132',
    _ch,
    'entfällt',
    '2026-06-22 16:00',
    '2026-06-22 17:00',
    seriesOverride: true,
  ),
  _row(
    'c283c71e',
    _ch,
    'entfällt',
    '2026-06-22 17:15',
    '2026-06-22 18:30',
    seriesOverride: true,
  ),
  _row(
    '616b436d',
    _ch,
    'Probe Alt',
    '2026-06-30 14:30',
    '2026-06-30 15:30',
    seriesOverride: true,
  ),
  _row(
    'f105bfc1',
    _ch,
    'Probe SATB',
    '2026-06-30 16:00',
    '2026-06-30 18:00',
    seriesOverride: true,
  ),
  _row('4c349e0e', _ev, 'Messe', '2026-06-30 18:00', '2026-06-30 19:30'),
  _meal(
    'm0613a',
    'Rindergulasch mit Butternudeln',
    '2026-06-13 12:50',
    '2026-06-13 13:15',
  ),
  _meal(
    'm0620a',
    'Veggie-Currywurst mit Pommes',
    '2026-06-20 12:50',
    '2026-06-20 13:15',
  ),
  _meal(
    'm0622a',
    'Süßkartoffel-Curry mit Reis und Naan',
    '2026-06-22 12:50',
    '2026-06-22 13:15',
  ),
  _meal(
    'm0622b',
    'Spaghetti Carbonara',
    '2026-06-22 18:30',
    '2026-06-22 19:00',
  ),
  _meal(
    'm0627a',
    'Hähnchenspieße mit Sauce Hollandaise',
    '2026-06-27 12:50',
    '2026-06-27 13:15',
  ),
  _meal(
    'm0628a',
    'Wammerl vom Schwein',
    '2026-06-28 12:50',
    '2026-06-28 13:15',
  ),

  // Juli 2026 (A4)
  _row(
    '059aecbd',
    _ch,
    'Probe Sopran/Alt',
    '2026-07-02 15:30',
    '2026-07-02 17:00',
    choirs: const [BackendChoir.giehl, BackendChoir.raedlinger],
    seriesOverride: true,
  ),
  _row(
    'c51e5066',
    _ch,
    'Probe Gesamt',
    '2026-07-03 13:15',
    '2026-07-03 15:00',
    seriesOverride: true,
  ),
  _row(
    '88cb4b7a',
    _ev,
    'Klingender Dom',
    '2026-07-03 19:30',
    '2026-07-03 20:00',
  ),
  _row(
    'd1e70954',
    _ev,
    'Konzert Uniworld',
    '2026-07-04 15:00',
    '2026-07-04 16:15',
    firstSchedule: '2026-07-04 12:45',
    lastSchedule: '2026-07-04 16:00',
  ),
  _row(
    '7175de4d',
    _ev,
    'Aufführung Uniworld',
    '2026-07-06 20:00',
    '2026-07-06 21:00',
  ),
  _row(
    'ae2ae5c6',
    _ev,
    'Konzert Niedermünster (BWQ)',
    '2026-07-10 19:30',
    '2026-07-10 20:30',
  ),
  _row(
    '35d91116',
    _ev,
    'Konzertreise Kaufungen – „DOMSPATZEN, JAZZ & SOUL“',
    '2026-07-12 16:00',
    '2026-07-12 18:00',
    isTrip: true,
    firstSchedule: '2026-07-11 09:15',
    lastSchedule: '2026-07-13 00:00',
  ),
  _meal(
    'm0711a',
    'Jägerschnitzel mit Kartoffelkroketten',
    '2026-07-11 12:50',
    '2026-07-11 13:15',
  ),
  _meal(
    'm0712a',
    'Spanferkelbraten mit Reiberknödel',
    '2026-07-12 12:50',
    '2026-07-12 13:15',
  ),
];

/// Einzelne Feiertage (`calendar_events`, Typ `break`).
final Set<DateTime> studyAccountHolidays = {
  DateTime(2026, 5, 1),
  DateTime(2026, 5, 14),
  DateTime(2026, 5, 25),
  DateTime(2026, 6, 4),
};

/// Ferientage aus `calendar_series` (Pfingstferien 26.05. bis 04.06.2026;
/// Sommerferien beginnen erst am 30.07.).
final Set<DateTime> studyAccountBreakDays = {
  for (
    var d = DateTime(2026, 5, 26);
    !d.isAfter(DateTime(2026, 6, 4));
    d = DateTime(d.year, d.month, d.day + 1)
  )
    d,
};
